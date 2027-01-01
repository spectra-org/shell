//! `modes@1` (198) as a daemon node, beside the engine that owns the modes:
//! its state is the engine's, its command is the client's `mode` message
//! (one writer, the same as `spectra mode`).

use std::sync::Arc;

use spectra_contracts::modes::{Command, Mode as Listed, Setting, State};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Manual, Mode, ModeStatus};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::watch;
use spectra_router::{NodeHandle, Out, Outcome};

const ID: &str = "modes@1";

/// The router's factory for the `modes` node (nodes/modes/node.toml). Call
/// it before the features start: the bus does not replay, and the node may
/// be started much later.
pub fn factory(bus: Bus) -> spectra_router::Factory {
    let seen = follow(&bus);
    Arc::new(move |h| Box::pin(run(h, bus.clone(), seen.clone())))
}

/// The engine's last states, kept from now on.
fn follow(bus: &Bus) -> watch::Receiver<State> {
    let mut rx = bus.subscribe();
    let (tx, seen) = watch::channel(State::default());
    spectra_core::rt::spawn(async move {
        loop {
            match rx.recv().await {
                Ok(Event::ModeStatesChanged(s)) => tx.send_modify(|state| *state = listed(&s)),
                Ok(_) | Err(RecvError::Lagged(_)) => {}
                Err(RecvError::Closed) => return,
            }
            if tx.is_closed() {
                return;
            }
        }
    });
    seen
}

fn listed(states: &[ModeStatus]) -> State {
    let modes = states
        .iter()
        .map(|s| Listed {
            name: s.mode.name().into(),
            on: s.on,
            setting: match s.setting {
                Manual::Auto => Setting::Auto,
                Manual::On => Setting::On,
                Manual::Off => Setting::Off,
            },
            switchable: s.switchable,
            reason: s.reason.clone(),
        })
        .collect();
    State { modes }
}

async fn run(h: NodeHandle, bus: Bus, mut seen: watch::Receiver<State>) -> anyhow::Result<()> {
    let state = seen.borrow_and_update().clone();
    h.publish(ID, serde_json::to_value(state)?);
    let mut following = true;
    loop {
        spectra_core::select! {
            r = seen.changed(), if following => match r {
                Ok(()) => {
                    let state = seen.borrow_and_update().clone();
                    h.publish(ID, serde_json::to_value(state)?);
                }
                // The daemon is stopping: the last state stays.
                Err(_) => following = false,
            },
            m = h.next() => match m {
                Some(Out::Command { id, name, args, .. }) => {
                    let outcome = match command(&seen.borrow(), &name, args) {
                        Ok(event) => {
                            bus.publish(event);
                            Outcome::ok()
                        }
                        Err(e) => Outcome::err(e),
                    };
                    h.reply(id, outcome);
                }
                Some(_) => {}
                None => return Ok(()),
            },
        }
    }
}

/// The client message for a command; refused for a mode that is not listed
/// or cannot be switched.
fn command(state: &State, name: &str, args: serde_json::Value) -> Result<Event, String> {
    let cmd = serde_json::json!({"name": name, "args": args});
    let Command::Set { mode, setting } =
        serde_json::from_value(cmd).map_err(|e| format!("{name}: {e}"))?;
    let known = state.modes.iter().find(|m| m.name == mode);
    match known {
        None => Err(format!("no mode {mode}")),
        Some(m) if !m.switchable => Err(format!("mode {mode} cannot be switched")),
        Some(_) => Ok(Event::Client(ClientMsg::Mode {
            mode: Mode::parse(&mode)?,
            setting: match setting {
                Setting::Auto => Manual::Auto,
                Setting::On => Manual::On,
                Setting::Off => Manual::Off,
            },
        })),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn status(name: &str, on: bool, switchable: bool) -> ModeStatus {
        ModeStatus {
            mode: Mode::parse(name).unwrap(),
            on,
            setting: Manual::Auto,
            switchable,
            reason: String::new(),
        }
    }

    #[test]
    fn set_becomes_the_clients_mode_message() {
        let state = listed(&[status("gaming", true, true), status("locked", false, false)]);
        assert!(state.modes[0].on);
        let set = |m: &str| command(&state, "set", json!({"mode": m, "setting": "off"}));
        assert_eq!(
            set("gaming").unwrap(),
            Event::Client(ClientMsg::Mode {
                mode: Mode::Gaming,
                setting: Manual::Off
            })
        );
        assert_eq!(set("nope").unwrap_err(), "no mode nope");
        assert_eq!(set("locked").unwrap_err(), "mode locked cannot be switched");
    }

    #[spectra_core::rt::test]
    async fn the_node_passes_the_contracts_suite() {
        let entry = spectra_contracts::all()
            .into_iter()
            .find(|e| e.spec.id.to_string() == ID)
            .unwrap();
        let bus = Bus::new();
        let factory = factory(bus.clone());
        bus.publish(Event::ModeStatesChanged(Arc::new(vec![status(
            "gaming", false, true,
        )])));
        spectra_contracts::suite::check(&entry, factory)
            .await
            .unwrap();
    }
}

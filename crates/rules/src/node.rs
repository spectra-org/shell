//! `modes@1` (198) as a daemon node, beside the engine that owns the modes:
//! its state is the engine's, its command is the client's `mode` message
//! (one writer, the same as `spectra mode`).

use spectra_contracts::modes::{Command, Mode as Listed, Setting, State};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Manual, Mode, ModeStatus};
use spectra_core::protocol::ClientMsg;
use spectra_router::{Mirror, NodeHandle};

const ID: &str = "modes@1";

/// The router's factory for the `modes` node (nodes/modes/node.toml); call
/// it before the features start.
pub fn factory(bus: Bus) -> spectra_router::Factory {
    spectra_router::mirror::<Node>(bus)
}

#[derive(Default)]
struct Node;

impl Mirror for Node {
    type State = State;

    fn follow(state: &mut State, ev: &Event) -> bool {
        let Event::ModeStatesChanged(s) = ev else {
            return false;
        };
        *state = listed(s);
        true
    }

    fn publish(&mut self, h: &NodeHandle, state: &State) -> anyhow::Result<()> {
        h.publish(ID, serde_json::to_value(state)?);
        Ok(())
    }

    fn command(
        &self,
        state: &State,
        _: &str,
        name: &str,
        args: serde_json::Value,
    ) -> Result<Event, String> {
        command(state, name, args)
    }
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

/// The client message for a command; refused for a mode that is not listed
/// or cannot be switched.
fn command(state: &State, name: &str, args: serde_json::Value) -> Result<Event, String> {
    let Command::Set { mode, setting } = spectra_router::parse_command(name, args)?;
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
        let entry = spectra_contracts::get(ID);
        let bus = Bus::new();
        let factory = factory(bus.clone());
        bus.publish(Event::ModeStatesChanged(std::sync::Arc::new(vec![status(
            "gaming", false, true,
        )])));
        spectra_contracts_test::suite::check(&entry, factory)
            .await
            .unwrap();
    }
}

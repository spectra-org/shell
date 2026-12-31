//! `brightness@1` (197) as a daemon node, beside the module that owns the
//! lights: its state is the module's, its commands are the module's bus
//! events (one writer per light, `[brightness] keys`).

use std::sync::Arc;

use spectra_contracts::brightness::{Command, Keyboard, Screen, State};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{BrightnessChange, BrightnessMap, KbdBacklight};
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::watch;
use spectra_router::{NodeHandle, Out, Outcome};

const ID: &str = "brightness@1";

/// The router's factory for the `brightness` node
/// (nodes/brightness/node.toml). Call it before the modules start: the bus
/// does not replay, and the node may be started much later.
pub fn factory(bus: Bus) -> spectra_router::Factory {
    let seen = follow(&bus);
    Arc::new(move |h| Box::pin(run(h, bus.clone(), seen.clone())))
}

/// The module's last state, kept from now on.
fn follow(bus: &Bus) -> watch::Receiver<State> {
    let mut rx = bus.subscribe();
    let (tx, seen) = watch::channel(State::default());
    spectra_core::rt::spawn(async move {
        loop {
            let ev = match rx.recv().await {
                Ok(e) => e,
                Err(RecvError::Lagged(_)) => continue,
                Err(RecvError::Closed) => return,
            };
            if let Some(map) = ev.part::<BrightnessMap>() {
                let monitors = map
                    .iter()
                    .map(|(name, &percent)| Screen {
                        name: name.clone(),
                        percent,
                    })
                    .collect();
                tx.send_modify(|s| s.monitors = monitors);
            } else if let Some(&KbdBacklight { level, max }) = ev.part() {
                tx.send_modify(|s| s.keyboard = Keyboard { level, max });
            }
            if tx.is_closed() {
                return;
            }
        }
    });
    seen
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

/// The module's event for a command, refused while there is nothing to control.
fn command(state: &State, name: &str, args: serde_json::Value) -> Result<Event, String> {
    let cmd = serde_json::json!({"name": name, "args": args});
    let cmd: Command = serde_json::from_value(cmd).map_err(|e| format!("{name}: {e}"))?;
    let screen = |monitor: &Option<String>| match monitor {
        _ if state.monitors.is_empty() => Err("no controllable monitor".to_string()),
        Some(m) if state.monitors.iter().all(|s| s.name != *m) => {
            Err(format!("no controllable monitor {m}"))
        }
        _ => Ok(()),
    };
    let keyboard = || match state.keyboard.max {
        0 => Err("no keyboard backlight".to_string()),
        _ => Ok(()),
    };
    Ok(match cmd {
        Command::Set { monitor, percent } => {
            screen(&monitor)?;
            let change = BrightnessChange::from_parts(Some(percent), None)?;
            Event::BrightnessSet { monitor, change }
        }
        Command::Step { monitor, steps } => {
            screen(&monitor)?;
            let change = BrightnessChange::Step(steps);
            Event::BrightnessSet { monitor, change }
        }
        Command::Key { focused, steps } => {
            screen(&None)?;
            Event::BrightnessKey {
                focused,
                step: steps,
            }
        }
        Command::SetKeyboard { level } => {
            keyboard()?;
            let level = u8::try_from(level).unwrap_or(u8::MAX);
            Event::KbdBrightnessSet(BrightnessChange::Value(level))
        }
        Command::StepKeyboard { steps } => {
            keyboard()?;
            Event::KbdBrightnessSet(BrightnessChange::Step(steps))
        }
    })
}

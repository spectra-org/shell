//! The brightness node (197): brightness@1 and its level@1, beside the
//! module that owns the lights: the state is the module's, the commands are
//! the module's bus events (one writer per light, `[brightness] keys`).

mod brightness;
mod follow;
pub(crate) mod level;

use std::sync::Arc;
use std::time::Instant;

use spectra_contracts::brightness::State;
use spectra_core::bus::Bus;
use spectra_core::rt::sync::watch;
use spectra_router::{NodeHandle, Out, Outcome};

const ID: &str = "brightness@1";
const LEVEL: &str = "level@1";

/// The router's factory for the `brightness` node
/// (nodes/brightness/node.toml). Call it before the modules start: the bus
/// does not replay, and the node may be started much later.
pub fn factory(bus: Bus) -> spectra_router::Factory {
    let seen = follow::follow(&bus);
    Arc::new(move |h| Box::pin(run(h, bus.clone(), seen.clone())))
}

async fn run(h: NodeHandle, bus: Bus, mut seen: watch::Receiver<State>) -> anyhow::Result<()> {
    let mut changes = level::Changes::default();
    let mut publish = |state: State| -> anyhow::Result<()> {
        h.publish(ID, serde_json::to_value(&state)?);
        h.publish(LEVEL, serde_json::to_value(level::levels(&state))?);
        // After the state, so a consumer shows the new value.
        for id in changes.check(&state, Instant::now()) {
            h.event(LEVEL, "show", serde_json::json!({ "id": id }));
        }
        Ok(())
    };
    publish(seen.borrow_and_update().clone())?;
    let mut following = true;
    loop {
        spectra_core::select! {
            r = seen.changed(), if following => match r {
                Ok(()) => {
                    let state = seen.borrow_and_update().clone();
                    publish(state)?;
                }
                // The daemon is stopping: the last state stays.
                Err(_) => following = false,
            },
            m = h.next() => match m {
                Some(Out::Command { id, contract, name, args, .. }) => {
                    let event = if contract.to_string() == LEVEL {
                        level::command(&seen.borrow(), &name, args)
                    } else {
                        brightness::command(&seen.borrow(), &name, args)
                    };
                    let outcome = match event {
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

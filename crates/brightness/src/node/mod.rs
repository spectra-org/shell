//! The brightness node (197): brightness@1 and its level@1, beside the
//! module that owns the lights: the state is the module's, the commands are
//! the module's bus events (one writer per light, `[brightness] keys`).

mod brightness;
pub(crate) mod level;

use std::time::Instant;

use spectra_contracts::brightness::{Keyboard, Screen, State};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{BrightnessMap, KbdBacklight};
use spectra_router::{Mirror, NodeHandle};

const ID: &str = "brightness@1";
const LEVEL: &str = "level@1";

/// The router's factory for the `brightness` node
/// (nodes/brightness/node.toml); call it before the modules start.
pub fn factory(bus: Bus) -> spectra_router::Factory {
    spectra_router::mirror::<Node>(bus)
}

#[derive(Default)]
struct Node {
    changes: level::Changes,
}

impl Mirror for Node {
    type State = State;

    fn follow(s: &mut State, ev: &Event) -> bool {
        if let Some(map) = ev.part::<BrightnessMap>() {
            s.monitors = map
                .iter()
                .map(|(name, &percent)| Screen {
                    name: name.clone(),
                    percent,
                })
                .collect();
        } else if let Some(&KbdBacklight { level, max }) = ev.part() {
            s.keyboard = Keyboard { level, max };
        } else {
            return false;
        }
        true
    }

    fn publish(&mut self, h: &NodeHandle, state: &State) -> anyhow::Result<()> {
        h.publish(ID, serde_json::to_value(state)?);
        h.publish(LEVEL, serde_json::to_value(level::levels(state))?);
        // After the state, so a consumer shows the new value.
        for id in self.changes.check(state, Instant::now()) {
            h.event(LEVEL, "show", serde_json::json!({ "id": id }));
        }
        Ok(())
    }

    fn command(
        &self,
        state: &State,
        contract: &str,
        name: &str,
        args: serde_json::Value,
    ) -> Result<Event, String> {
        if contract == LEVEL {
            level::command(state, name, args)
        } else {
            brightness::command(state, name, args)
        }
    }
}

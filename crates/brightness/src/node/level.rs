//! level@1: a level per monitor and the keyboard backlight's, and which of
//! them to show.

use std::collections::BTreeMap;
use std::time::{Duration, Instant};

use spectra_contracts::brightness::State;
use spectra_contracts::level::{self, Command, Item, Tone};
use spectra_core::bus::Event;
use spectra_core::model::BrightnessChange;

/// A monitor that appears stays quiet this long (its first readings).
const QUIET: Duration = Duration::from_secs(1);

const KEYBOARD: &str = "keyboard";

fn id(monitor: &str) -> String {
    format!("brightness:{monitor}")
}

pub fn levels(state: &State) -> level::State {
    let mut levels: Vec<Item> = state
        .monitors
        .iter()
        .map(|m| Item {
            id: id(&m.name),
            icon: "light_mode".into(),
            value: Some(f64::from(m.percent) / 100.0),
            monitor: Some(m.name.clone()),
            tone: Tone::Secondary,
            ..Item::default()
        })
        .collect();
    let kbd = state.keyboard;
    if kbd.max > 0 {
        levels.push(Item {
            id: KEYBOARD.into(),
            icon: "keyboard".into(),
            value: Some(f64::from(kbd.level) / f64::from(kbd.max)),
            off: kbd.level == 0,
            label: "Keyboard".into(),
            steps: Some(kbd.max),
            tone: Tone::Tertiary,
            ..Item::default()
        });
    }
    level::State { levels }
}

/// The values last seen.
#[derive(Default)]
pub struct Changes {
    /// Monitor name -> its percent and until when it is quiet.
    monitors: BTreeMap<String, (u8, Instant)>,
    keyboard: Option<u32>,
}

impl Changes {
    /// The ids whose value changed since the last state.
    pub fn check(&mut self, state: &State, now: Instant) -> Vec<String> {
        let mut changed = Vec::new();
        let last = std::mem::take(&mut self.monitors);
        for m in &state.monitors {
            let quiet = match last.get(&m.name) {
                Some(&(percent, quiet)) => {
                    if percent != m.percent && now >= quiet {
                        changed.push(id(&m.name));
                    }
                    quiet
                }
                None => now + QUIET,
            };
            self.monitors.insert(m.name.clone(), (m.percent, quiet));
        }
        let kbd = (state.keyboard.max > 0).then_some(state.keyboard.level);
        if let (Some(was), Some(is)) = (self.keyboard, kbd)
            && was != is
        {
            changed.push(KEYBOARD.into());
        }
        self.keyboard = kbd;
        changed
    }
}

/// The module's event for a command.
pub fn command(state: &State, name: &str, args: serde_json::Value) -> Result<Event, String> {
    let cmd = serde_json::json!({"name": name, "args": args});
    let cmd: Command = serde_json::from_value(cmd).map_err(|e| format!("{name}: {e}"))?;
    let (Command::Set { id, .. } | Command::Step { id, .. } | Command::Toggle { id }) = &cmd;
    let max = state.keyboard.max;
    let monitor = match id.strip_prefix("brightness:") {
        Some(m) if state.monitors.iter().any(|s| s.name == m) => Some(m.to_string()),
        Some(m) => return Err(format!("no controllable monitor {m}")),
        None if id == KEYBOARD && max > 0 => None,
        None => return Err(format!("no level {id}")),
    };
    let byte = |v: f64| v.round().clamp(0.0, 255.0) as u8;
    let change = match cmd {
        Command::Toggle { id } => return Err(format!("{id} cannot be muted")),
        Command::Set { value, .. } => {
            let full = if monitor.is_some() { 100 } else { max };
            BrightnessChange::Value(byte(value.clamp(0.0, 1.0) * f64::from(full)))
        }
        Command::Step { dir, .. } => BrightnessChange::Step(dir),
    };
    Ok(match monitor {
        Some(m) => Event::BrightnessSet {
            monitor: Some(m),
            change,
        },
        None => Event::KbdBrightnessSet(change),
    })
}

//! brightness@1's commands.

use spectra_contracts::brightness::{Command, State};
use spectra_core::bus::Event;
use spectra_core::model::BrightnessChange;

/// The module's event for a command, refused while there is nothing to control.
pub fn command(state: &State, name: &str, args: serde_json::Value) -> Result<Event, String> {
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

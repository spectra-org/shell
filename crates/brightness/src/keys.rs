//! The brightness keys (`[brightness] keys`) and the shell's keyboard
//! backlight requests.

use serde::Deserialize;
use spectra_core::model::BrightnessChange;
use spectra_core::protocol::ClientMsg;

use crate::State;
use crate::detect::is_panel;

#[derive(Deserialize, Debug, Clone, Copy, PartialEq, Eq, Default, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum Keys {
    /// The monitor the pointer is on (what the keys always did).
    #[default]
    Focused,
    /// Every controllable monitor.
    All,
    /// The laptop's panel; the focused monitor when there is none.
    Panel,
}

impl State {
    pub(crate) fn client(&mut self, m: ClientMsg) {
        match m {
            ClientMsg::BrightnessKey { focused, step } => {
                let target = match self.cfg.keys {
                    Keys::All => None,
                    Keys::Focused => focused,
                    Keys::Panel => self
                        .values
                        .keys()
                        .find(|n| is_panel(n))
                        .cloned()
                        .or(focused),
                };
                // "focused" without one known yet: nothing rather than all.
                if target.is_none() && self.cfg.keys != Keys::All {
                    return;
                }
                self.set(target, BrightnessChange::Step(step));
            }
            ClientMsg::KbdBrightness { value, step } => {
                match BrightnessChange::from_parts(value, step) {
                    Ok(c) => self.kbd_set(c),
                    Err(e) => eprintln!("{e}"),
                }
            }
            _ => {}
        }
    }
}

//! Display settings (182): the domain. Layout rules (`arrange`), profiles
//! per set of monitors (`profiles`, persisted through `LayoutStore`), the
//! window rescue (`rescue`) and the try-then-keep service (`service`); the
//! compositor behind `spectra_core::displays::DisplayBackend`.

pub mod arrange;
mod info;
pub mod profiles;
pub mod rescue;
pub mod service;

pub use profiles::{FileStore, LayoutStore};
pub use rescue::Mode as RescueMode;
pub use service::Displays;

use serde::Deserialize;

/// `rescue`: a mode, or a bool (on is `auto`).
#[derive(Deserialize, schemars::JsonSchema)]
#[serde(untagged)]
enum RescueSetting {
    Mode(RescueMode),
    On(bool),
}

fn rescue_mode<'de, D: serde::Deserializer<'de>>(d: D) -> Result<RescueMode, D::Error> {
    Ok(match RescueSetting::deserialize(d)? {
        RescueSetting::Mode(m) => m,
        RescueSetting::On(true) => RescueMode::Auto,
        RescueSetting::On(false) => RescueMode::Off,
    })
}

/// `[displays]`: the Displays page, profiles and the window rescue.
#[derive(Deserialize, Debug, Clone, PartialEq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Changing displays from Spectra (the page, Super+P, `spectra
    /// displays`); off: Spectra only reads them.
    pub enable: bool,
    /// Seconds a tried layout waits for Keep before it goes back.
    #[schemars(range(min = 5, max = 120))]
    pub confirm_s: u32,
    /// Apply a kept layout again whenever its set of monitors is
    /// connected (hotplug, login).
    pub profiles: bool,
    /// Windows come back: what was on an unplugged monitor goes to the main
    /// one and returns when it is plugged in again (any port). `auto`: each
    /// window into the same slot when workspaces are per monitor (hyprsplit),
    /// else whole workspaces; `true` is `auto`, `false` is `off`.
    #[serde(deserialize_with = "rescue_mode")]
    #[schemars(with = "RescueSetting")]
    pub rescue: RescueMode,
}

impl Default for Config {
    fn default() -> Self {
        Config {
            enable: true,
            confirm_s: 15,
            profiles: true,
            rescue: RescueMode::Auto,
        }
    }
}

impl Config {
    pub fn confirm(&self) -> std::time::Duration {
        std::time::Duration::from_secs(u64::from(self.confirm_s.clamp(5, 120)))
    }
}

#[cfg(test)]
pub mod fake;

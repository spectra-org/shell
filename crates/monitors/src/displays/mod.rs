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
pub use service::Displays;

use serde::Deserialize;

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
    /// Windows come back: workspaces on an unplugged monitor go to the main
    /// one and return when it is plugged in again (any port).
    pub rescue: bool,
}

impl Default for Config {
    fn default() -> Self {
        Config {
            enable: true,
            confirm_s: 15,
            profiles: true,
            rescue: true,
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

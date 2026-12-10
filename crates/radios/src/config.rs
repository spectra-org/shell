//! `[radios]`.

use serde::Deserialize;

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Airplane mode over rfkill and Bluetooth pairing through Spectra's
    /// agent. Wi-Fi and Bluetooth themselves are the bar's (`wifi`,
    /// `bluetooth` entries).
    pub enable: bool,
}

impl Default for Config {
    fn default() -> Self {
        Config { enable: true }
    }
}

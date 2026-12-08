//! `[power]`.

use anyhow::bail;
use serde::Deserialize;

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Read the battery (UPower) and the power profile (power-profiles-daemon).
    pub enable: bool,
    /// Percent at or under which the battery is low: a notification once
    /// per discharge, the bar entry in peach (1-100).
    #[schemars(range(min = 1, max = 100))]
    pub low: u8,
    /// Percent at or under which the battery is critical: another
    /// notification, the bar entry in error (0-100, under `low`; 0 = none).
    #[schemars(range(max = 100))]
    pub critical: u8,
    /// Send the low and critical notifications.
    pub notify: bool,
}

impl Default for Config {
    fn default() -> Self {
        Config {
            enable: true,
            low: 15,
            critical: 5,
            notify: true,
        }
    }
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        if !(1..=100).contains(&self.low) {
            bail!("power: low must be 1-100, got {}", self.low);
        }
        if self.critical >= self.low {
            bail!(
                "power: critical must be under low ({}), got {}",
                self.low,
                self.critical
            );
        }
        Ok(())
    }
}

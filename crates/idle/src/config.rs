//! `[idle]` and `[idle.battery]`.

use anyhow::bail;
use serde::Deserialize;
use spectra_core::model::{IdleInfo, Mode};

#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum IdleMode {
    /// No idle actions.
    Off,
    /// Lock and screens off after the timeouts, always.
    Timer,
    /// The timer, but not while one of `except_modes` is on.
    Context,
}

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// When idle actions run.
    pub mode: IdleMode,
    /// Minutes idle before the session locks (0-1440, 0 = never).
    #[schemars(range(max = 1440))]
    pub lock_after_min: u64,
    /// Minutes idle before the screens turn off (0-1440, 0 = never).
    #[schemars(range(max = 1440))]
    pub screens_off_after_min: u64,
    /// With `mode = "context"`: no idle actions while one of these modes is on.
    pub except_modes: Vec<Mode>,
    /// Apps that ask to stay awake (a playing video, a call) hold the idle actions off.
    pub respect_inhibitors: bool,
    /// `[idle.battery]`: the stages while on battery (needs `[power]`).
    pub battery: Battery,
}

/// The stages while running on the battery. Each unset one takes the
/// `[idle]` value (dim and suspend: never). Seconds, 0 = never.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Battery {
    /// Seconds idle before the panel dims (0-86400; unset: no dim).
    #[schemars(range(max = 86400))]
    pub dim_after: Option<u64>,
    /// Seconds idle before the session locks (0-86400; unset: `lock_after_min`).
    #[schemars(range(max = 86400))]
    pub lock_after: Option<u64>,
    /// Seconds idle before the screens turn off (0-86400; unset: `screens_off_after_min`).
    #[schemars(range(max = 86400))]
    pub screens_off_after: Option<u64>,
    /// Seconds idle before the computer suspends (0-86400; unset: never).
    /// Runs the launcher's suspend command.
    #[schemars(range(max = 86400))]
    pub suspend_after: Option<u64>,
    /// While dimmed the panel's backlight is at this percent of its value (0-100).
    #[schemars(range(max = 100))]
    pub dim_percent: u8,
    /// While dimmed, a pill says when the screens go off.
    pub dim_hint: bool,
}

impl Default for Battery {
    fn default() -> Self {
        Battery {
            dim_after: None,
            lock_after: None,
            screens_off_after: None,
            suspend_after: None,
            dim_percent: 30,
            dim_hint: true,
        }
    }
}

impl Default for Config {
    fn default() -> Self {
        Self {
            mode: IdleMode::Off,
            lock_after_min: 10,
            screens_off_after_min: 15,
            except_modes: vec![Mode::Gaming, Mode::Sharing],
            respect_inhibitors: true,
            battery: Battery::default(),
        }
    }
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        for (name, v) in [
            ("lock_after_min", self.lock_after_min),
            ("screens_off_after_min", self.screens_off_after_min),
        ] {
            if v > 1440 {
                bail!("idle: {name} must be 0-1440, got {v}");
            }
        }
        let b = &self.battery;
        for (name, v) in [
            ("dim_after", b.dim_after),
            ("lock_after", b.lock_after),
            ("screens_off_after", b.screens_off_after),
            ("suspend_after", b.suspend_after),
        ] {
            if let Some(v) = v
                && v > 86400
            {
                bail!("idle: battery.{name} must be 0-86400, got {v}");
            }
        }
        if b.dim_percent > 100 {
            bail!(
                "idle: battery.dim_percent must be 0-100, got {}",
                b.dim_percent
            );
        }
        Ok(())
    }

    /// The timeouts in force, on battery or not.
    pub fn info(&self, on_battery: bool) -> IdleInfo {
        let (lock, off) = (self.lock_after_min * 60, self.screens_off_after_min * 60);
        let b = &self.battery;
        let pick = |v: Option<u64>, ac: u64| if on_battery { v.unwrap_or(ac) } else { ac };
        IdleInfo {
            enable: self.mode != IdleMode::Off,
            dim_after_s: pick(b.dim_after, 0),
            lock_after_s: pick(b.lock_after, lock),
            screens_off_after_s: pick(b.screens_off_after, off),
            suspend_after_s: pick(b.suspend_after, 0),
            respect_inhibitors: self.respect_inhibitors,
            on_battery,
            dimmed: false,
            dim_hint: b.dim_hint,
        }
    }
}

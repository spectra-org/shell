use serde::{Deserialize, Serialize};

/// The idle stages the shell measures.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum IdleStage {
    /// The panel's backlight down and a scrim (166 ID1).
    Dim,
    Lock,
    ScreensOff,
    Suspend,
}

/// The idle timeouts in force (the battery's while on battery) and the dim
/// stage's state. 0 s means never.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct IdleInfo {
    pub enable: bool,
    pub dim_after_s: u64,
    pub lock_after_s: u64,
    pub screens_off_after_s: u64,
    pub suspend_after_s: u64,
    pub respect_inhibitors: bool,
    /// The battery's timeouts are in force.
    pub on_battery: bool,
    /// The dim stage holds now: the shell lays its scrim.
    pub dimmed: bool,
    /// The "Screens off in …" pill while dimmed.
    pub dim_hint: bool,
}

impl Default for IdleInfo {
    fn default() -> Self {
        IdleInfo {
            enable: false,
            dim_after_s: 0,
            lock_after_s: 600,
            screens_off_after_s: 900,
            suspend_after_s: 0,
            respect_inhibitors: true,
            on_battery: false,
            dimmed: false,
            dim_hint: true,
        }
    }
}

crate::part!(IdleInfo = "idle");

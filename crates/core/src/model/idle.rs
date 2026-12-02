use serde::{Deserialize, Serialize};

/// The two idle stages.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum IdleStage {
    Lock,
    ScreensOff,
}

/// Idle configuration.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct IdleInfo {
    pub enable: bool,
    pub lock_after_s: u64,
    pub screens_off_after_s: u64,
    pub respect_inhibitors: bool,
}

impl Default for IdleInfo {
    fn default() -> Self {
        IdleInfo {
            enable: false,
            lock_after_s: 600,
            screens_off_after_s: 900,
            respect_inhibitors: true,
        }
    }
}

crate::part!(IdleInfo = "idle");

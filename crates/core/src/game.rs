//! Game overlay types: the session, the stats history, FPS, GPU
//! details, the overlay settings and clips. Re-exported by `model`.

use serde::{Deserialize, Serialize};

/// A game session: starts when a game comes on screen and survives
/// it leaving the screen for `[gaming] session_grace_s`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct GameSession {
    pub class: String,
    /// The game window's process (0 = unknown); the shell finds the game's
    /// audio streams by it.
    pub pid: i32,
    /// Unix seconds.
    pub started: u64,
    /// Unix seconds the game left the screen; `None` while on screen.
    pub away_since: Option<u64>,
}

/// Stats samples per value, oldest first; `None` = no reading.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct StatsHistory {
    pub cpu: Vec<Option<f32>>,
    pub gpu: Vec<Option<f32>>,
    pub ram: Vec<Option<f32>>,
}

/// Frame rate of the game on screen, from MangoHud's log.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Fps {
    /// MangoHud's average over its sampling period.
    pub fps: f32,
    /// The last frame time, ms.
    pub frametime_ms: f32,
    /// 1% low over the last minute (fps), `None` with too few frames.
    pub low1: Option<f32>,
    /// Worst frame time of the graph's span, ms.
    pub max_ms: f32,
    /// Worst frame time per second, oldest first (the graph); `None` = a
    /// second without rows.
    pub graph: Vec<Option<f32>>,
}

/// GPU details: hwmon and amdgpu sysfs; each `None` when not readable.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct GpuDetail {
    pub temp_c: Option<f32>,
    pub clock_mhz: Option<f32>,
    pub power_w: Option<f32>,
    pub vram_used_gb: Option<f32>,
    pub vram_total_gb: Option<f32>,
}

/// Game mode settings the shell needs.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct GamingInfo {
    /// `replace` or `stack`.
    pub dock: String,
    /// Where the overlay lives: `panel` or `strip`.
    pub overlay: String,
    /// The strip's edge: `top` or `bottom`.
    pub strip_edge: String,
    /// Voice chat apps for the mixer (names as in streams.js).
    pub voice: Vec<String>,
}

impl Default for GamingInfo {
    fn default() -> Self {
        GamingInfo {
            dock: "replace".into(),
            overlay: "panel".into(),
            strip_edge: "top".into(),
            voice: vec![],
        }
    }
}

/// Clips: the gpu-screen-recorder replay buffer while a game session
/// lives; `saved` is the last clip's file name.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ClipsInfo {
    pub enable: bool,
    pub active: bool,
    pub length_s: u32,
    pub saved: Option<String>,
    pub error: Option<String>,
}

crate::part!(GamingInfo = "gaming");

crate::part!(ClipsInfo = "clips");

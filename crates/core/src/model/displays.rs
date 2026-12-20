//! The display model (182): outputs, what each one should run, and the
//! `displays` state part. Compositor-free: crates/monitors owns the logic,
//! a compositor adapter (crates/hyprland) carries it out.

use serde::{Deserialize, Serialize};

/// Variable refresh: off, on, or only for fullscreen windows.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Vrr {
    #[default]
    Off,
    On,
    Fullscreen,
}

/// A video mode; `refresh` in Hz.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct VideoMode {
    pub width: i32,
    pub height: i32,
    pub refresh: f64,
}

/// What one output should run (or runs). `output` is its connector now;
/// `mirror` the connector of the output it shows.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct OutputSetting {
    pub output: String,
    pub enabled: bool,
    pub mode: VideoMode,
    pub x: i32,
    pub y: i32,
    pub scale: f64,
    /// Quarter turns clockwise, 0–3.
    pub transform: u8,
    pub mirror: Option<String>,
    pub vrr: Vrr,
    pub ten_bit: bool,
}

impl Default for OutputSetting {
    fn default() -> Self {
        OutputSetting {
            output: String::new(),
            enabled: true,
            mode: VideoMode::default(),
            x: 0,
            y: 0,
            scale: 1.0,
            transform: 0,
            mirror: None,
            vrr: Vrr::Off,
            ten_bit: false,
        }
    }
}

impl OutputSetting {
    /// The size it takes on the desktop (rotated, scaled), in logical pixels.
    pub fn logical(&self) -> (i32, i32) {
        let (w, h) = if self.transform % 2 == 1 {
            (self.mode.height, self.mode.width)
        } else {
            (self.mode.width, self.mode.height)
        };
        let s = if self.scale > 0.0 { self.scale } else { 1.0 };
        (
            (f64::from(w) / s).round() as i32,
            (f64::from(h) / s).round() as i32,
        )
    }

    /// Takes room on the desktop: on and not mirroring another.
    pub fn placed(&self) -> bool {
        self.enabled && self.mirror.is_none()
    }
}

/// An output the compositor knows, also when it is turned off.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Output {
    pub description: String,
    pub make: String,
    pub model: String,
    /// Empty when the monitor reports none.
    pub serial: String,
    pub modes: Vec<VideoMode>,
    /// What it runs now (its connector in `now.output`).
    pub now: OutputSetting,
}

impl Output {
    pub fn name(&self) -> &str {
        &self.now.output
    }
}

/// One output on the page: the model, its identity and its map number.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct OutputInfo {
    #[serde(flatten)]
    pub output: Output,
    /// Its identity (`serial:…`, `desc:…` or the connector).
    pub key: String,
    /// 1-based, left to right: the map's and Identify's number.
    pub number: u32,
    pub main: bool,
    /// A laptop's built-in panel.
    pub panel: bool,
}

/// A layout being tried: the Keep? dialog counts down `seconds`.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Trying {
    pub seq: u64,
    pub seconds: u32,
}

/// One saved profile (a layout per set of monitors).
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ProfileSummary {
    pub name: String,
    /// The set's identities, ` + ` between.
    pub key: String,
    /// The monitors connected now are this set.
    pub current: bool,
}

/// Where the main monitor comes from.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum MainFrom {
    /// The largest monitor (no config, no pick).
    #[default]
    Largest,
    /// `[monitors] main`.
    Config,
    /// Picked on the page for this set of monitors (overrides config).
    Page,
}

/// The `displays` state part (182).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct DisplaysInfo {
    pub enable: bool,
    pub outputs: Vec<OutputInfo>,
    pub trying: Option<Trying>,
    /// This set's saved profile, if any.
    pub profile: Option<String>,
    pub profiles: Vec<ProfileSummary>,
    /// A set of monitors with no saved profile appeared (the notice).
    pub new_set: bool,
    /// The compositor loads the kept file; `None` unknown.
    pub loaded: Option<bool>,
    /// The line that makes the compositor load it.
    pub include_line: String,
    /// The main monitor's connector.
    pub main: Option<String>,
    pub main_from: MainFrom,
    /// Grows on every Identify.
    pub identify_seq: u64,
    /// The current layout for your own config.
    pub export_lua: String,
    pub export_nix: String,
    /// The last apply's error.
    pub error: Option<String>,
    /// The answer to the last `displays_snap`.
    pub snapped: Option<Snapped>,
}

crate::part!(DisplaysInfo = "displays");

/// A dragged layout, snapped: `seq` is the request's.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Snapped {
    pub seq: u64,
    pub outputs: Vec<OutputSetting>,
}

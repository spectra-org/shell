use serde::{Deserialize, Serialize};

/// The minimal design's style.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum LookStyle {
    /// Filled surfaces, like Caelestia.
    #[default]
    Filled,
    /// Outlined, floating surfaces.
    Outlined,
    /// Quiet, flat surfaces.
    Flat,
}

/// The shell's font; all ship with Spectra.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum LookFont {
    #[default]
    Rubik,
    Inter,
    Geist,
}

/// How much room the minimal look takes (166 DS2, an experiment):
/// today's sizes, one step down the scale for small screens (bar 40, type,
/// spacing, corners and the launcher smaller), or compact while every
/// screen is smaller than `[look] compact_below` (a laptop alone).
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum LookDensity {
    #[default]
    Comfortable,
    Compact,
    Auto,
}

/// A screen size in logical px.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ScreenSize {
    pub width: u32,
    pub height: u32,
}

impl ScreenSize {
    pub const fn new(width: u32, height: u32) -> ScreenSize {
        ScreenSize { width, height }
    }

    /// "1600x1000" (spaces around the x allowed); both sides over 0.
    pub fn parse(s: &str) -> Option<ScreenSize> {
        let (w, h) = s.split_once(['x', 'X', '×'])?;
        let w: u32 = w.trim().parse().ok()?;
        let h: u32 = h.trim().parse().ok()?;
        (w > 0 && h > 0).then_some(ScreenSize::new(w, h))
    }
}

/// `density = "auto"` is compact while every screen is smaller than this.
pub const COMPACT_BELOW: ScreenSize = ScreenSize::new(1600, 1000);

fn compact_below() -> ScreenSize {
    COMPACT_BELOW
}

/// The minimal look's style, font and density.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct LookInfo {
    pub style: LookStyle,
    pub font: LookFont,
    #[serde(default)]
    pub density: LookDensity,
    /// `density = "auto"`: compact while every screen is smaller than this.
    #[serde(default = "compact_below")]
    pub compact_below: ScreenSize,
}

impl Default for LookInfo {
    fn default() -> Self {
        LookInfo {
            style: LookStyle::default(),
            font: LookFont::default(),
            density: LookDensity::default(),
            compact_below: COMPACT_BELOW,
        }
    }
}

crate::part!(LookInfo = "look");

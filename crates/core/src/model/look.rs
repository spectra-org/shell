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
/// screen is smaller than 1600 × 1000 logical px (a laptop alone).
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

/// The minimal look's style, font and density.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct LookInfo {
    pub style: LookStyle,
    pub font: LookFont,
    #[serde(default)]
    pub density: LookDensity,
}

crate::part!(LookInfo = "look");

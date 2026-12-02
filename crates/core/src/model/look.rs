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

/// The minimal look's style and font.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct LookInfo {
    pub style: LookStyle,
    pub font: LookFont,
}

crate::part!(LookInfo = "look");

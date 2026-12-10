//! `[theme]` and `[look]`.

use anyhow::anyhow;
use serde::Deserialize;
use spectra_core::model::{
    COMPACT_BELOW, LookDensity, LookFont, LookStyle, SHIPPED_SCHEME, ScreenSize,
};

/// Where the colours come from.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Source {
    /// A scheme file (`scheme`).
    #[default]
    Scheme,
    /// Generated from the wallpaper of `monitor`.
    Wallpaper,
}

/// The Material scheme variant; `Auto` picks by how colourful the wallpaper
/// is, as caelestia-cli's smart mode does.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum VariantChoice {
    #[default]
    Auto,
    TonalSpot,
    Vibrant,
    Expressive,
    Fidelity,
    Content,
    Neutral,
    Monochrome,
    Rainbow,
    FruitSalad,
}

/// Dark or light; `Auto` follows the wallpaper's brightness (caelestia-cli).
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum ModeChoice {
    #[default]
    Auto,
    Dark,
    Light,
}

/// Which monitors' wallpapers make the colours.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Wallpapers {
    /// Every monitor's: their quantized colours merged, then the seed scored
    /// from them (a colour of one picture, steered by what they share).
    All,
    /// Only the `monitor` one's.
    #[default]
    Main,
    /// The `monitor` one's hue and tone, its chroma the mean of all seeds'.
    Nudge,
    /// One monitor's seed: the one whose hue the most colourful pixels of
    /// all wallpapers share.
    Pick,
}

/// How much each monitor's wallpaper counts with several.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Weight {
    /// The same for every monitor.
    #[default]
    Equal,
    /// By the monitor's pixels.
    Area,
}

/// `[theme]`: the colour scheme every Spectra app uses.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct ThemeConfig {
    /// The scheme: a name (shipped, or `~/.config/spectra/schemes/<name>.json`)
    /// or an absolute or `~/` path to a base16 YAML (the file Stylix is
    /// seeded with; light or dark from its `variant`). With
    /// `source = "wallpaper"` the colours until the first wallpaper is read,
    /// and when it can't be. A bad file warns and falls back to the default.
    pub scheme: String,
    pub source: Source,
    pub variant: VariantChoice,
    pub mode: ModeChoice,
    /// Which monitors' wallpapers make the colours.
    pub wallpapers: Wallpapers,
    /// How much each wallpaper counts (`wallpapers` other than `"main"`).
    pub weight: Weight,
    /// The main wallpaper's monitor, a role or monitor spec: the only one
    /// with `wallpapers = "main"`, the base with `"nudge"`, the tie-break with
    /// `"pick"`.
    pub monitor: String,
    /// Material's contrast level, -1 (less) to 1 (more).
    #[schemars(range(min = -1.0, max = 1.0))]
    pub contrast: f64,
    /// Cross-fade the colours when they change.
    pub transition: bool,
    /// Follow the wallpaper picker's preview (on any monitor; with
    /// `wallpapers = "main"` only on that one).
    pub follow_preview: bool,
}

impl Default for ThemeConfig {
    fn default() -> Self {
        Self {
            scheme: SHIPPED_SCHEME.into(),
            source: Source::Scheme,
            variant: VariantChoice::Auto,
            mode: ModeChoice::Auto,
            wallpapers: Wallpapers::Main,
            weight: Weight::Equal,
            monitor: "main".into(),
            contrast: 0.0,
            transition: true,
            follow_preview: true,
        }
    }
}

pub(crate) fn valid_name(n: &str) -> bool {
    (1..=64).contains(&n.len())
        && n.bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
}

impl ThemeConfig {
    pub fn validate(&self) -> anyhow::Result<()> {
        if !valid_name(&self.scheme) && !crate::scheme_path::is_path(&self.scheme) {
            return Err(anyhow!(
                "theme: scheme {:?} must be 1-64 characters of a-z, 0-9 and -, or an absolute or ~/ path",
                self.scheme
            ));
        }
        if !(-1.0..=1.0).contains(&self.contrast) {
            return Err(anyhow!(
                "theme: contrast must be -1.0 to 1.0, got {}",
                self.contrast
            ));
        }
        if self.monitor.trim().is_empty() {
            return Err(anyhow!("theme: monitor must name a monitor or role"));
        }
        Ok(())
    }
}

/// `[look]`: the minimal design's style, font and density.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct LookConfig {
    pub style: LookStyle,
    pub font: LookFont,
    /// `"comfortable"` (default), `"compact"` or `"auto"` (compact while
    /// every screen is smaller than `compact_below`). An experiment
    /// (166 DS2): the shell only; the apps keep their sizes.
    pub density: LookDensity,
    /// `density = "auto"`: compact while every screen is smaller than this
    /// (logical px, `"<width>x<height>"`; smaller in either side counts).
    #[serde(deserialize_with = "screen_size")]
    pub compact_below: String,
}

impl Default for LookConfig {
    fn default() -> Self {
        LookConfig {
            style: LookStyle::default(),
            font: LookFont::default(),
            density: LookDensity::default(),
            compact_below: format!("{}x{}", COMPACT_BELOW.width, COMPACT_BELOW.height),
        }
    }
}

impl LookConfig {
    /// `compact_below` as a size (checked when read).
    pub fn compact_size(&self) -> ScreenSize {
        ScreenSize::parse(&self.compact_below).unwrap_or(COMPACT_BELOW)
    }
}

/// A `"<width>x<height>"` string, refused unless both are over 0.
fn screen_size<'de, D: serde::Deserializer<'de>>(d: D) -> Result<String, D::Error> {
    let s = String::deserialize(d)?;
    match ScreenSize::parse(&s) {
        Some(_) => Ok(s),
        None => Err(serde::de::Error::custom(format!(
            "compact_below must be \"<width>x<height>\" (e.g. \"1600x1000\"), got {s:?}"
        ))),
    }
}

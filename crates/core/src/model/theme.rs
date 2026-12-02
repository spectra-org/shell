use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

/// Colour roles every scheme defines.
pub const THEME_ROLES: [&str; 28] = [
    "primary",
    "onPrimary",
    "primaryContainer",
    "onPrimaryContainer",
    "secondary",
    "onSecondary",
    "secondaryContainer",
    "onSecondaryContainer",
    "tertiary",
    "onTertiary",
    "tertiaryContainer",
    "onTertiaryContainer",
    "surface",
    "surfaceContainerLowest",
    "surfaceContainerLow",
    "surfaceContainer",
    "surfaceContainerHigh",
    "surfaceContainerHighest",
    "onSurface",
    "onSurfaceVariant",
    "outline",
    "outlineVariant",
    "error",
    "onError",
    "errorContainer",
    "onErrorContainer",
    "shadow",
    "scrim",
];

/// Optional palette roles a scheme may add: named hues
/// for recolouring app icons. A scheme without them stays valid.
pub const PALETTE_ROLES: [&str; 9] = [
    "red", "peach", "yellow", "green", "teal", "sky", "blue", "mauve", "pink",
];

/// Name and JSON of the scheme that ships with spectra.
pub const SHIPPED_SCHEME: &str = "catppuccin-macchiato";
pub const SHIPPED_SCHEME_JSON: &str = include_str!("../../schemes/catppuccin-macchiato.json");
/// Every scheme that ships, by name: the default and its light twin.
pub const SHIPPED_SCHEMES: [(&str, &str); 2] = [
    (SHIPPED_SCHEME, SHIPPED_SCHEME_JSON),
    (
        "catppuccin-latte",
        include_str!("../../schemes/catppuccin-latte.json"),
    ),
];

/// Light or dark colours: a scheme file is dark unless it says `"mode":
/// "light"`; a wallpaper scheme may be either (`[theme] mode`).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ThemeMode {
    #[default]
    Dark,
    Light,
}

/// The scheme in use: its name and role -> `#rrggbb`, light or dark
/// (a wallpaper scheme is named "wallpaper").
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ThemeInfo {
    pub scheme: String,
    pub colours: BTreeMap<String, String>,
    #[serde(default)]
    pub mode: ThemeMode,
    /// The picture a wallpaper scheme was made from: the shell starts
    /// the colour change on that picture's first frame. None for a file.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub source: Option<String>,
    /// Made from the picker's preview, not a picked wallpaper: the shell
    /// shows it, other apps (spectra-theming) wait for the pick.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub preview: bool,
}

impl Default for ThemeInfo {
    fn default() -> Self {
        ThemeInfo {
            scheme: SHIPPED_SCHEME.into(),
            colours: serde_json::from_str(SHIPPED_SCHEME_JSON).expect("shipped scheme parses"),
            mode: ThemeMode::Dark,
            source: None,
            preview: false,
        }
    }
}

crate::part!(ThemeInfo = "theme");

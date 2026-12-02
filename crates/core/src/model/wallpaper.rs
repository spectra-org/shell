use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

/// How a wallpaper fills its monitor.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Fit {
    #[default]
    Cover,
    Contain,
    Center,
    Tile,
}

/// What one monitor shows; `path` is None when nothing applies.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
pub struct WallpaperView {
    pub path: Option<String>,
    pub fit: Fit,
}

/// Resolved wallpaper per monitor name.
pub type WallpaperMap = BTreeMap<String, WallpaperView>;

/// One image found under the wallpaper dir.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct WallpaperItem {
    pub path: String,
    pub rel: String,
    pub private: bool,
    /// Its cached thumbnail: the file once made, `""` while it
    /// is being made, absent without a cache for it (off, or it failed): the
    /// picker then decodes the picture itself.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub thumb: Option<String>,
}

/// The scanned image list, sorted by `rel`.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct WallpaperList {
    pub dir: String,
    pub items: Vec<WallpaperItem>,
    /// The wallpaper per mode in use (absolute): the remembered choice, else
    /// `[wallpaper.modes]`.
    #[serde(default)]
    pub modes: BTreeMap<super::Mode, String>,
    /// The private folders (relative to `dir`): `private` and the picker's.
    #[serde(default)]
    pub private: Vec<String>,
    /// The ones from `private` in the config: not unset from the picker.
    #[serde(default)]
    pub private_config: Vec<String>,
    /// The picker shows its choices (`[wallpaper] picker_choices`).
    #[serde(default)]
    pub choices: bool,
    /// Wallpaper sets (128): the saved ones and the config's, by name.
    #[serde(default)]
    pub sets: Vec<WallpaperSet>,
    /// The set applied last, if any.
    #[serde(default)]
    pub set: Option<ActiveSet>,
}

crate::part!(WallpaperMap = "wallpaper");

/// One picture of a wallpaper set: a monitor selector (a position role
/// such as `main` or `left-of-main`, or any monitor spec) and its path.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct SetPicture {
    pub monitor: String,
    pub path: String,
}

/// A wallpaper set (128): one picture per monitor, switched together.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct WallpaperSet {
    pub name: String,
    /// Declared in the config: not deleted or replaced at runtime.
    #[serde(default)]
    pub config: bool,
    /// Left to right as saved.
    pub pictures: Vec<SetPicture>,
    /// Which picture drives the colours: a monitor selector or `"all"`;
    /// none: `[theme]` decides.
    #[serde(default)]
    pub seed: Option<String>,
    /// Where each picture goes on the monitors connected now
    /// (connector -> path).
    #[serde(default)]
    pub placed: BTreeMap<String, String>,
    /// A picture lies in a private folder: hidden during a share.
    #[serde(default)]
    pub private: bool,
}

/// The set applied last; `changed`: the monitors whose picture was changed
/// by hand since.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ActiveSet {
    pub name: String,
    #[serde(default)]
    pub changed: Vec<String>,
}

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use super::{BarAudio, BarTray};

/// Which screen edge the bar sits on.
#[derive(Clone, Copy, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum BarPosition {
    #[default]
    Left,
    Right,
}

/// How a flush bar meets the screen edges it touches: `all` also rounds
/// the two screen corners away from it, `round` only its own two.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum BarCorners {
    #[default]
    All,
    Round,
    Square,
}

/// The bar's workspaces entry.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct BarWorkspaces {
    /// At least this many workspace slots show (more while a higher one is
    /// active or used), 1-30.
    #[schemars(range(min = 1, max = 30))]
    pub shown: u32,
    /// Workspaces per monitor block (ids 1-10, 11-20, …); 0 lists the
    /// workspaces on the bar's monitor by name instead.
    pub per_monitor: u32,
    pub look: WorkspacesLook,
    pub special: BarSpecial,
    pub only: WorkspacesOnly,
    /// Each shown workspace lists its windows' symbols (by app class,
    /// never the title); the merged looks never do.
    pub windows: bool,
    /// With `only = "active"`: only the focused window's symbol is filled,
    /// the others outlined; off: all filled. `only = "all"` always fills all.
    pub focused: bool,
    /// At most this many window symbols per workspace, the rest as "+N"
    /// (the focused one stays in); 0: no cap. 0-30.
    #[schemars(range(max = 30))]
    pub max_windows: u32,
    /// The wheel over the workspaces moves the bar's monitor to the next or
    /// previous workspace.
    pub scroll: bool,
}

impl Default for BarWorkspaces {
    fn default() -> Self {
        Self {
            shown: 5,
            per_monitor: 10,
            look: WorkspacesLook::default(),
            special: BarSpecial::default(),
            only: WorkspacesOnly::default(),
            windows: true,
            focused: true,
            max_windows: 0,
            scroll: true,
        }
    }
}

/// Special workspaces in the bar: where, which, and what the open one
/// shows. `icons` maps a bare name (no `special:`) to a Material Symbol; the
/// shell has built-in ones and falls back to the first letter.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct BarSpecial {
    pub place: SpecialPlace,
    pub show: SpecialShow,
    pub when: SpecialWhen,
    /// The open special workspace also shows its name (upright).
    pub name: bool,
    /// The open special workspace also shows its windows' symbols.
    pub windows: bool,
    /// Special workspace name (without `special:`) -> Material Symbol glyph,
    /// over the built-in ones.
    pub icons: BTreeMap<String, String>,
}

/// Where special workspaces sit: their own pill under the workspaces,
/// at the end of the workspace pill, or over the workspaces while one is open.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum SpecialPlace {
    #[default]
    Pill,
    Inline,
    Swap,
}

/// When special workspaces show at all: only while one is open on the
/// bar's monitor (like Caelestia), or always.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum SpecialWhen {
    #[default]
    Open,
    Always,
}

/// Which special workspaces show: every one that exists, or only the
/// open one.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum SpecialShow {
    #[default]
    All,
    Open,
}

/// Which workspaces the bar shows: every one (`all`), or only its
/// monitor's active one, its number and its windows (`active`).
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum WorkspacesOnly {
    #[default]
    All,
    Active,
}

/// How the bar's workspaces are drawn: dot or number labels, with one
/// window-symbol row per window, or merged backgrounds for runs of used ones.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "kebab-case")]
pub enum WorkspacesLook {
    #[default]
    Dots,
    Numbers,
    NumbersMerged,
    DotsMerged,
}

/// The bar's clock entry.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct BarClock {
    /// A Qt date-time format (`hh`, `mm`, `ddd` …); a newline breaks the
    /// line. Default: hours over minutes.
    pub format: String,
}

impl Default for BarClock {
    fn default() -> Self {
        Self {
            format: "hh\nmm".into(),
        }
    }
}

/// When the privacy entry shows its microphone and camera chips.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum PrivacyShow {
    /// A chip only while in use (or the microphone is blocked).
    #[default]
    Used,
    /// Always, dim outlines while idle.
    Always,
}

/// The bar's privacy entry: the share chip, microphone and camera.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct BarPrivacy {
    pub show: PrivacyShow,
}

/// The bar's `status` pill (166 NW3) and the Wi-Fi and Bluetooth popouts
/// (also the lone `wifi` and `bluetooth` entries').
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct BarStatus {
    /// The pill's glyphs, in order: `wifi`, `bluetooth`, `battery`. A glyph
    /// without its hardware takes no space; Bluetooth also goes while off.
    pub icons: Vec<String>,
    /// Opened by the Wi-Fi popout's "Open the sign-in page" on a captive
    /// portal (a plain http page the portal can intercept).
    pub portal_url: String,
    /// The Bluetooth popout searches for new devices while it is open.
    pub discover: bool,
}

impl Default for BarStatus {
    fn default() -> Self {
        Self {
            icons: ["wifi", "bluetooth", "battery"].map(String::from).to_vec(),
            portal_url: "http://neverssl.com".into(),
            discover: true,
        }
    }
}

/// When the Nextcloud entry shows (174).
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum NextcloudShow {
    /// Only while something happens: a run longer than 2 s, a conflict, an
    /// error, a pause or a sign-in needed (NB1).
    #[default]
    Active,
    /// Always, a quiet cloud while all is synced (NB2).
    Always,
}

/// The bar's Nextcloud entry: the folder sync's state and its popout.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct BarNextcloud {
    pub show: NextcloudShow,
}

/// One bar's resolved configuration.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Bar {
    pub enable: bool,
    pub position: BarPosition,
    pub corners: BarCorners,
    /// The entries top to bottom, groups flattened.
    pub entries: Vec<String>,
    /// The layout's groups as `[first, last]` indices into `entries`, each
    /// drawn as one pill.
    pub groups: Vec<[usize; 2]>,
    pub workspaces: BarWorkspaces,
    pub tray: BarTray,
    pub clock: BarClock,
    pub audio: BarAudio,
    pub privacy: BarPrivacy,
    pub status: BarStatus,
    pub nextcloud: BarNextcloud,
}

impl Default for Bar {
    fn default() -> Self {
        Self {
            enable: true,
            position: BarPosition::Left,
            corners: BarCorners::All,
            entries: ["workspaces", "spacer", "tray", "clock", "audio", "modes"]
                .map(String::from)
                .to_vec(),
            groups: Vec::new(),
            workspaces: BarWorkspaces::default(),
            tray: BarTray::default(),
            clock: BarClock::default(),
            audio: BarAudio::default(),
            privacy: BarPrivacy::default(),
            status: BarStatus::default(),
            nextcloud: BarNextcloud::default(),
        }
    }
}

/// The default bar plus per-monitor overrides, keyed by monitor name.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct BarInfo {
    pub default: Bar,
    pub monitors: BTreeMap<String, Bar>,
}

crate::part!(BarInfo = "bar");

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bar_toml_defaults() {
        assert_eq!(toml::from_str::<Bar>("").unwrap(), Bar::default());
    }

    #[test]
    fn bar_unknown_key_rejected() {
        assert!(toml::from_str::<Bar>("entriez = []").is_err());
        assert!(toml::from_str::<Bar>("[clock]\nfromat = \"x\"").is_err());
    }
}

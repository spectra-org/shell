use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use super::SuperTap;

/// How the launcher selection is drawn: a sliding tint or a filled pill.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum LauncherLook {
    #[default]
    Tint,
    Filled,
}

/// Where the launcher opens.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum LauncherPosition {
    #[default]
    Bottom,
    Top,
    Center,
    Bar,
    Corner,
}

/// Launcher data for clients: launch counts and the config they need.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct LauncherInfo {
    pub counts: BTreeMap<String, u32>,
    pub hidden: Vec<String>,
    pub terminal: Vec<String>,
    #[serde(default)]
    pub look: LauncherLook,
    #[serde(default)]
    pub position: LauncherPosition,
    #[serde(default)]
    pub favourites: Vec<String>,
    /// What starts the commands mode, e.g. ">".
    #[serde(default = "default_launcher_prefix")]
    pub prefix: String,
    /// The commands mode's rows, in order.
    #[serde(default)]
    pub commands: Vec<LauncherCommand>,
    /// Seconds a guarded command counts down before it runs.
    #[serde(default = "default_launcher_countdown")]
    pub countdown_s: u32,
    /// The SUPER tap.
    #[serde(default)]
    pub super_tap: SuperTap,
}

fn default_launcher_prefix() -> String {
    ">".into()
}

fn default_launcher_countdown() -> u32 {
    5
}

impl Default for LauncherInfo {
    fn default() -> Self {
        Self {
            counts: BTreeMap::new(),
            hidden: Vec::new(),
            terminal: vec!["kitty".into()],
            look: LauncherLook::default(),
            position: LauncherPosition::default(),
            favourites: Vec::new(),
            prefix: default_launcher_prefix(),
            commands: Vec::new(),
            countdown_s: default_launcher_countdown(),
            super_tap: SuperTap::default(),
        }
    }
}

/// Who carries out a launcher command: the shell itself (open a panel,
/// lock, a mode) or the daemon, which runs the command's argv.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum LauncherCommandKind {
    #[default]
    Shell,
    Run,
}

/// One row of the launcher's commands mode.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct LauncherCommand {
    /// Stable id: "dnd", "power.shutdown", "custom.0", …
    pub id: String,
    pub name: String,
    #[serde(default)]
    pub description: String,
    /// A Material Symbols name.
    pub icon: String,
    #[serde(default)]
    pub kind: LauncherCommandKind,
    /// Counts down first; Esc cancels.
    #[serde(default)]
    pub guarded: bool,
    /// "spectra" | "power" | "custom".
    #[serde(default)]
    pub section: String,
    /// More words the search matches.
    #[serde(default)]
    pub keywords: Vec<String>,
}

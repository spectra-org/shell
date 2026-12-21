//! `state.plugins` (184): every plugin the config names, its health, and the
//! command modules' values. One registry for every tier: command modules
//! (tier 1), QML plugins (tier 2) and process plugins (tier 3) report here.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

/// What a plugin is.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum PluginKind {
    /// `[[bar.custom]]`: a command the daemon runs (tier 1).
    #[default]
    Command,
    /// A QML folder loaded into the shell (tier 2).
    Qml,
    /// A service with its own socket (tier 3).
    Process,
}

/// A plugin's health, the same for every tier.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Health {
    /// Placed nowhere: not started.
    #[default]
    Off,
    /// Started, no value or answer yet.
    Starting,
    Running,
    /// Failed; tries again after `retry_s` (`tries` of `max_tries` spent).
    BackingOff,
    /// Gave up after its tries (or a restart can't help): `reason` says why.
    Stopped,
    /// Needs another api or format than this Spectra speaks.
    Incompatible,
}

impl Health {
    /// Shown nowhere and needs the user: the Settings dot.
    pub fn failed(self) -> bool {
        matches!(self, Health::Stopped | Health::Incompatible)
    }
}

/// One plugin as Settings › Plugins shows it.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct PluginStatus {
    pub name: String,
    pub kind: PluginKind,
    /// Where it comes from: `config.toml [[bar.custom]]`, a folder, a store path.
    pub source: String,
    /// What it runs (`vpn-ctl status · stream`, `every 60 s`).
    pub detail: String,
    /// The slots it fills (`bar`, `popout`, `widget`).
    pub slots: Vec<String>,
    /// The api it asks for (tiers 2 and 3).
    pub api: Option<String>,
    /// A bar entry (or another slot) places it.
    pub placed: bool,
    pub health: Health,
    /// Why it is not running, or a warning while it runs (a bad line).
    pub reason: String,
    pub tries: u32,
    pub max_tries: u32,
    /// Seconds to the next try while backing off.
    pub retry_s: Option<u32>,
    /// Unix seconds of the last change of `health`.
    pub since: Option<u64>,
    /// Its log file.
    pub log: String,
    /// The log's last lines when it failed.
    pub tail: Vec<String>,
}

/// A command module line's `state`.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ModuleState {
    #[default]
    On,
    Off,
    Busy,
    Warn,
    Error,
}

/// One row of a command module's popout (its `menu` command).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct MenuRow {
    pub label: String,
    pub sub: String,
    pub icon: String,
    pub checked: bool,
}

/// A command module's value, as the bar draws it.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct ModuleView {
    pub text: String,
    /// Waybar's short form; the bar prefers it (a 48 px bar fits ~4 characters).
    pub alt: String,
    pub icon: String,
    pub tooltip: String,
    pub state: ModuleState,
    pub class: Vec<String>,
    pub percentage: Option<u8>,
    /// Hide text, tooltip and menu labels while sharing.
    pub private: bool,
    /// The clicks it answers (`click`, `right_click`, …).
    pub actions: Vec<String>,
    /// It has a `menu`: a click opens the popout.
    pub menu: bool,
    /// The menu's rows from its last run.
    pub rows: Vec<MenuRow>,
}

/// `state.plugins`.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct PluginsInfo {
    /// Every plugin in config order.
    pub list: Vec<PluginStatus>,
    /// The command modules the bar shows now (running, with a value), by
    /// name: a failed one is absent, so its entry hides (184 PE2).
    pub modules: BTreeMap<String, ModuleView>,
    /// Some plugin stopped or is incompatible (Settings' dot).
    pub failing: bool,
}

crate::part!(PluginsInfo = "plugins");

/// `{"type":"plugin","op":…,"name":…}`: a client acts on a plugin.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PluginOp {
    Click,
    RightClick,
    MiddleClick,
    ScrollUp,
    ScrollDown,
    /// Run the `menu` command (the popout opened).
    Menu,
    /// Run the `exec` of the menu's row `row`.
    Pick,
    /// Start it again now, its tries reset.
    Restart,
    /// Open its log (xdg-open).
    Log,
}

impl PluginOp {
    /// The click ops' names, as `ModuleView::actions` lists them.
    pub fn click_name(self) -> Option<&'static str> {
        Some(match self {
            PluginOp::Click => "click",
            PluginOp::RightClick => "right_click",
            PluginOp::MiddleClick => "middle_click",
            PluginOp::ScrollUp => "scroll_up",
            PluginOp::ScrollDown => "scroll_down",
            _ => return None,
        })
    }
}

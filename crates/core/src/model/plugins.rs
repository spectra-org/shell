//! `state.plugins` (184): every plugin the config names, its health, and
//! its program's values. One kind of plugin: a program, a look, or both.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

/// A plugin's health, the same for every plugin.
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
    /// Its program's mode (`interval`, `running`, `stream`); `None`: no program.
    pub program: Option<crate::model::CustomMode>,
    /// It has a look (QML files) of its own.
    pub look: bool,
    /// Where it comes from: `config.toml [[bar.custom]]`, a folder, a store path.
    pub source: String,
    /// What it runs (`vpn-ctl status · stream`, `every 60 s`).
    pub detail: String,
    /// The slots it fills (`bar`, `popout`, `widget`).
    pub slots: Vec<String>,
    /// The api it asks for (`plugin.toml`, a running program's `hello`).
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
    /// Its settings, declared (`plugin.toml` `[settings]`) or not, as rows.
    #[serde(default)]
    pub settings: Vec<crate::model::SettingRow>,
    /// `plugin.toml`'s version and description (empty for `[[bar.custom]]`).
    #[serde(default)]
    pub version: String,
    #[serde(default)]
    pub description: String,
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

/// A program's value, as the bar draws it (and the look reads it).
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
    /// The value's `data`: anything, for the plugin's look (`plugin.data`).
    #[serde(default)]
    pub data: serde_json::Value,
}

/// `state.plugins`.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct PluginsInfo {
    /// Every plugin in config order.
    pub list: Vec<PluginStatus>,
    /// The programs' values the bar shows now (running, with a value), by
    /// name: a failed one is absent, so its entry hides (184 PE2).
    pub modules: BTreeMap<String, ModuleView>,
    /// Some plugin stopped or is incompatible (Settings' dot).
    pub failing: bool,
    /// The plugins' looks the shell loads, by name.
    #[serde(default)]
    pub qml: BTreeMap<String, QmlPlugin>,
    /// Every running plugin's launcher commands, in config order (185).
    #[serde(default)]
    pub commands: Vec<crate::model::PluginCommand>,
    /// The latest command for the shell to carry out.
    #[serde(default)]
    pub ask: Option<crate::model::PluginAsk>,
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
    /// A QML plugin loaded into `slot` (the shell's report).
    Loaded,
    /// A QML plugin failed to load into `slot`, or threw: `text` says why.
    Failed,
    /// A QML plugin's `run(argv)`: one `plugin_out` with its stdout and code.
    Run,
    /// A QML plugin's `stream(argv)`: a `plugin_out` per line, then its code.
    Stream,
    /// End the stream `id`.
    Stop,
    /// A QML plugin's `log(text)`: a line in its log.
    LogLine,
    /// A look's `send(message)`: `text` (JSON) goes to its program.
    Send,
    /// Run its launcher command `text` (the id): the launcher, a keybind,
    /// `spectra plugin run`.
    Command,
    /// Its window was shown (`text` "open") or closed ("closed").
    Window,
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

/// A QML plugin the shell loads (tier 2): checked by the daemon (manifest,
/// api, the import lint), placed, enabled. `state.plugins.qml[name]`.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct QmlPlugin {
    /// Its folder.
    pub dir: String,
    pub version: String,
    /// The api it asks for (`1`, `1.0`).
    pub api: String,
    /// Each slot's entry file, an absolute path (`bar`, `popout`, `widget`).
    pub slots: BTreeMap<String, String>,
    /// Its own `[plugins.<name>.settings]`.
    pub settings: serde_json::Value,
    /// `[plugins.<name>.widget]`: where its desktop widget sits (none: no widget).
    pub widget: Option<PluginWidget>,
    /// Bumped by a restart: the shell loads it anew.
    pub rev: u32,
    /// Its window (a `window` slot), title, icon, size and mode.
    #[serde(default)]
    pub window: Option<crate::model::PluginWindow>,
}

/// A QML plugin's desktop widget: the placement every widget has (056).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct PluginWidget {
    /// Its corner (or `center`).
    pub position: Option<crate::model::Position>,
    /// The connector, e.g. `DP-1` (no role or `desc:` selector yet);
    /// empty: the first monitor.
    pub monitor: String,
    /// Moves away when windows cover its spot.
    pub follow: crate::model::Follow,
    /// The card's width in px (default 320).
    pub size: Option<u32>,
}

/// Where a plugin's `run`/`stream` output goes: the asking client's writer.
/// Equal only to itself.
#[derive(Clone, Debug)]
pub struct ReplyTo(
    pub std::sync::Arc<crate::rt::sync::mpsc::UnboundedSender<crate::protocol::ServerMsg>>,
);

impl PartialEq for ReplyTo {
    fn eq(&self, other: &Self) -> bool {
        std::sync::Arc::ptr_eq(&self.0, &other.0)
    }
}

/// A QML plugin's `run` or `stream` (`op`), carried out by the plugins
/// feature; its output goes back to `reply` as `plugin_out` with `id`.
#[derive(Clone, Debug, PartialEq)]
pub struct PluginCall {
    pub name: String,
    pub id: u64,
    pub op: PluginOp,
    pub argv: Vec<String>,
    pub reply: ReplyTo,
}

/// `plugin_out`: a QML plugin's `run` or `stream` output, `lines` so far;
/// `done` with the exit `code` (none: killed) or `error` (it never ran).
#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct PluginOut {
    pub name: String,
    pub id: u64,
    pub lines: Vec<String>,
    pub done: bool,
    pub code: Option<i32>,
    pub error: Option<String>,
}

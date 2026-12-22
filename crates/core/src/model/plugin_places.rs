//! What a plugin adds beyond the bar (185): its declared settings as
//! Settings › Plugins shows them, and its launcher commands.

use serde::{Deserialize, Serialize};

/// One of a plugin's settings, as its row in Settings › Plugins: the
/// declared type and limits from `plugin.toml`, the value from the config.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct SettingRow {
    pub key: String,
    /// `bool`, `number`, `string`, `choice`, `list`; empty: not declared.
    #[serde(rename = "type")]
    pub kind: String,
    pub description: String,
    /// What the config sets, else the default.
    pub value: serde_json::Value,
    /// The declared default (null: none).
    pub default: serde_json::Value,
    /// The config sets it.
    pub set: bool,
    pub min: Option<f64>,
    pub max: Option<f64>,
    pub unit: String,
    pub integer: bool,
    pub max_length: Option<usize>,
    pub choices: Vec<String>,
    /// A list of tables: its items' field names.
    pub fields: Vec<String>,
    /// Why the config's value is refused (the plugin gets the default).
    pub error: String,
}

/// What a launcher command does.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CommandAction {
    /// A message to its program (`send`), or the program's own command.
    #[default]
    Send,
    /// A shell line in the plugin's folder.
    Exec,
    /// Opens the plugin's window.
    Window,
    /// Opens the plugin's popout.
    Popout,
    /// A pick list from rows (the launcher shows them, a pick runs one).
    Rows,
}

/// One launcher command of a plugin (`[[commands]]`, or announced by its
/// running program). `state.plugins.commands`.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct PluginCommand {
    /// The plugin's name.
    pub plugin: String,
    /// Unique in the plugin; the keybind's last part.
    pub id: String,
    pub name: String,
    pub description: String,
    pub icon: String,
    pub keywords: Vec<String>,
    pub action: CommandAction,
    /// A running program's command: `on`, `off`, `busy` (empty: none).
    pub state: String,
}

/// How a plugin's window sits: floating (default) or tiled.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum WindowMode {
    #[default]
    Float,
    Tile,
}

/// A plugin's window (`[look] window`, `[window]` in `plugin.toml`, the
/// config's `[plugins.<name>.window]` over it): an app window like
/// Settings; Spectra draws the frame.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct PluginWindow {
    /// Default: the plugin's name.
    pub title: String,
    /// A Material Symbols name (default `extension`).
    pub icon: String,
    /// Its preferred size, `[w, h]` (at least 480 × 360).
    pub size: Option<[u32; 2]>,
    pub mode: WindowMode,
}

/// `[plugins.<name>.window]`: the config's say over a plugin's window.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct PluginWindowPrefs {
    /// `float` (default) or `tile`.
    pub mode: WindowMode,
    /// Its size, `[w, h]`, over the plugin's own (at least 480 × 360).
    pub size: Option<[u32; 2]>,
}

/// The daemon asks the shell to carry out a command it can't (open a
/// window, a popout or a pick list): a keybind or `spectra plugin run`.
/// `seq` grows with each ask.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct PluginAsk {
    pub seq: u64,
    pub plugin: String,
    pub command: String,
    pub action: CommandAction,
}

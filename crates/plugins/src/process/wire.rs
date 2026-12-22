//! The process plugin protocol's messages as types, api 1: what
//! `spectra plugin schema` exports (the docs site's reference). Spectra's
//! side is written from `ToPlugin`; the plugin's side is read leniently
//! by `proto::parse` (a test keeps the two in step).

use schemars::JsonSchema;
use serde::{Deserialize, Serialize};
use serde_json::Value;

/// A message from the plugin: one JSON object per line on its stdout.
#[derive(Clone, Debug, Serialize, Deserialize, JsonSchema)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum FromPlugin {
    /// The first message, within 10 s of the start. Lines before it are
    /// logged and skipped.
    Hello {
        /// Informational: the config's name wins.
        #[serde(default)]
        name: String,
        /// The plugin's own version, for the log.
        #[serde(default)]
        version: String,
        /// The api it speaks: `1`, `"1"` or `"1.0"`. Spectra runs it when
        /// it speaks that major and has that minor.
        api: Value,
        /// The clicks it answers (`click`, `right_click`, `middle_click`,
        /// `scroll_up`, `scroll_down`); left out: all of them. A right click
        /// it doesn't answer opens the popout.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        actions: Option<Vec<String>>,
    },
    /// The bar entry's value; the first one shows the entry. The same keys
    /// as a command module's line.
    State {
        /// The entry's text.
        #[serde(default)]
        text: String,
        /// The short form the bar prefers (it fits about four characters).
        #[serde(default)]
        alt: String,
        /// A Material Symbols name.
        #[serde(default)]
        icon: String,
        /// Shown on hover.
        #[serde(default)]
        tooltip: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        state: Option<Level>,
        /// Waybar's classes, kept for scripts that print them.
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        class: Vec<String>,
        /// 0 to 100, for an entry that shows a level.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        percentage: Option<u8>,
        /// The shell hides the text, the tooltip and the menu's labels while
        /// a screen share is on.
        #[serde(default)]
        private: bool,
        /// Anything, for the plugin's look: its QML reads it as
        /// `plugin.data` (api 1.1).
        #[serde(default, skip_serializing_if = "Value::is_null")]
        data: Value,
    },
    /// The popout's rows: send it whenever they change, or on `open`. The
    /// first one makes a left click open the popout.
    Menu {
        /// Top to bottom.
        rows: Vec<Row>,
    },
    /// A Spectra notification titled `<name>: <summary>`; at most 3 a
    /// minute, more are dropped (and logged).
    Notify {
        /// The title after the plugin's name.
        summary: String,
        /// The text under it.
        #[serde(default)]
        body: String,
    },
    /// A line in the plugin's log.
    Log {
        /// The line.
        text: String,
    },
    /// `ok: false` shows `reason` as a warning in Settings while the plugin
    /// keeps running; `ok: true` clears it.
    Health {
        /// Healthy again (`true`) or not.
        ok: bool,
        /// Why not, shown in Settings.
        #[serde(default)]
        reason: String,
    },
    /// Its launcher commands (api 1.2), replacing the ones it sent before:
    /// rows in the launcher's `>` mode and keybinds
    /// `spectra:plugin:<name>:<id>`. A pick comes back as `command`.
    Commands {
        /// In the order the launcher lists them.
        commands: Vec<Command>,
    },
}

/// One launcher command of a running program.
#[derive(Clone, Debug, Default, Serialize, Deserialize, JsonSchema)]
#[serde(default)]
pub struct Command {
    /// Lowercase letters, digits and `-`; the keybind's last part.
    pub id: String,
    /// The launcher row's text.
    pub name: String,
    /// A second line under it.
    pub description: String,
    /// A Material Symbols name.
    pub icon: String,
    /// More words the search finds it by.
    pub keywords: Vec<String>,
    /// Shown at the row's end: `on`, `off` or `busy`.
    pub state: String,
}

/// How the entry is drawn; `busy` spins its glyph.
#[derive(Clone, Copy, Debug, Serialize, Deserialize, JsonSchema)]
#[serde(rename_all = "snake_case")]
pub enum Level {
    On,
    Off,
    Busy,
    Warn,
    Error,
}

/// One row of the popout.
#[derive(Clone, Debug, Default, Serialize, Deserialize, JsonSchema)]
#[serde(default)]
pub struct Row {
    /// What a `pick` of this row sends back (never its index).
    pub id: String,
    /// The row's text.
    pub label: String,
    /// A second line under the label.
    pub sub: String,
    /// A Material Symbols name.
    pub icon: String,
    /// Drawn as the current choice.
    pub checked: bool,
}

/// A message from Spectra: one JSON object per line on the plugin's stdin.
/// When stdin closes, exit.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, JsonSchema)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum ToPlugin {
    /// The answer to `hello`: from here the plugin is Running.
    Welcome {
        /// The api this Spectra speaks (`"1.2"`).
        api: String,
        /// The `[plugins.<name>.settings]` table.
        settings: Value,
        /// A screen share is on now.
        sharing: bool,
    },
    /// The bar entry was clicked.
    Click { button: Button },
    /// The wheel on the bar entry.
    Scroll { direction: Direction },
    /// Its popout opened: a good moment for a fresh `menu`.
    Open,
    /// A menu row was picked.
    Pick {
        /// The row's `id`.
        id: String,
    },
    /// The plugin's look sent this (`plugin.send(data)` in its QML; api 1.1).
    Message {
        /// What the look sent: any JSON value.
        data: Value,
    },
    /// A screen share started or ended.
    Sharing {
        /// A share is on now.
        on: bool,
    },
    /// The settings changed (reserved: a config change restarts the plugin
    /// today).
    Settings {
        /// The new `[plugins.<name>.settings]` table.
        settings: Value,
    },
    /// One of its launcher commands was picked or its keybind pressed (api 1.2).
    Command {
        /// The command's `id`.
        id: String,
    },
    /// Its window was shown (`open: true`) or closed (api 1.2).
    Window {
        /// Shown now.
        open: bool,
    },
    /// The daemon stops or restarts the plugin: exit soon. After 1 s (at
    /// once on a restart) its process group gets SIGTERM.
    Stop,
}

/// Which button.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize, JsonSchema)]
#[serde(rename_all = "snake_case")]
pub enum Button {
    Left,
    Right,
    Middle,
}

/// Which way the wheel turned.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize, JsonSchema)]
#[serde(rename_all = "snake_case")]
pub enum Direction {
    Up,
    Down,
}

/// Both directions as JSON Schema, with the api they belong to.
pub fn schema() -> Value {
    serde_json::json!({
        "api": super::proto::api(),
        "from_plugin": schemars::schema_for!(FromPlugin),
        "to_plugin": schemars::schema_for!(ToPlugin),
    })
}

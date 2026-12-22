//! A plugin's program (184): `[[bar.custom]]` (a small plugin defined in
//! config.toml) and a plugin folder's `[program]` share these fields. Here,
//! not in the plugins crate: the bar checks its entries against it.

use serde::{Deserialize, Serialize};

/// How a plugin's program runs.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum CustomMode {
    /// Run `exec` every `interval` seconds; its last line is the value.
    #[default]
    Interval,
    /// Run `exec` once and keep it running; every line is a new value
    /// (Waybar's continuous scripts); nothing is sent to it.
    Stream,
    /// Run `exec` once and keep it running; it talks JSON lines with
    /// Spectra on its stdin and stdout (docs/plugins/protocol.md).
    Running,
}

/// A plugin's program: `[[bar.custom]]` (with its `name`) or a plugin
/// folder's `[program]` (without). Like Waybar's `custom` module; Spectra
/// draws it unless the plugin has a look of its own.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct CustomModule {
    /// Its name (`[[bar.custom]]` only): the bar entry `plugin:<name>` (or
    /// `custom:<name>`) and its log `$XDG_STATE_HOME/spectra/plugins/<name>.log`.
    /// Letters, digits, `-` and `_`.
    pub name: String,
    /// The command (`sh -c`; a plugin folder's runs in that folder). Each
    /// line it prints is one value: JSON `{"text", "icon", "tooltip",
    /// "state", "data"}` (`state`: on, off, busy, warn, error; `data`:
    /// anything, for the plugin's look; Waybar's `alt`, `class` and
    /// `percentage` are read too), or plain text. In `running` mode its
    /// lines are the protocol's messages instead.
    pub exec: String,
    /// `interval` (default), `running` or `stream`.
    pub mode: CustomMode,
    /// Seconds between runs in `interval` mode (1-86400, default 5).
    #[schemars(range(min = 1, max = 86400))]
    pub interval: u32,
    /// A command run on a left click (without `menu`; with it a click opens
    /// the popout).
    pub on_click: Option<String>,
    /// A command run on a right click.
    pub on_right_click: Option<String>,
    /// A command run on a middle click.
    pub on_middle_click: Option<String>,
    /// A command run on scrolling up over the entry.
    pub on_scroll_up: Option<String>,
    /// A command run on scrolling down over the entry.
    pub on_scroll_down: Option<String>,
    /// A command printing the popout's rows, one JSON line each:
    /// `{"label", "sub", "icon", "checked", "exec"}`; a row's `exec` runs
    /// when it is picked.
    pub menu: Option<String>,
    /// Hide the text, the tooltip and the menu's labels while sharing (the
    /// glyph stays).
    pub private: bool,
    /// The glyph (a Material Symbols name) when a line names none.
    pub icon: String,
    /// Added to its environment.
    pub env: std::collections::BTreeMap<String, String>,
    /// A plugin folder's `running` program: start it only while an entry
    /// places the plugin (default: while it is enabled, e.g. one that only
    /// notifies). A `[[bar.custom]]` always waits for its entry.
    pub on_demand: bool,
}

impl Default for CustomModule {
    fn default() -> Self {
        CustomModule {
            name: String::new(),
            exec: String::new(),
            mode: CustomMode::default(),
            interval: 5,
            on_click: None,
            on_right_click: None,
            on_middle_click: None,
            on_scroll_up: None,
            on_scroll_down: None,
            menu: None,
            private: false,
            icon: "extension".into(),
            env: std::collections::BTreeMap::new(),
            on_demand: false,
        }
    }
}

/// A plugin's name: what logs and entries are named after.
pub fn valid_plugin_name(name: &str) -> bool {
    !name.is_empty()
        && name.len() <= 64
        && name
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_')
}

impl CustomModule {
    /// The keys of the commands set besides `exec` (`on_click`, `menu`, ...).
    fn commands(&self) -> Vec<&'static str> {
        [
            ("on_click", &self.on_click),
            ("on_right_click", &self.on_right_click),
            ("on_middle_click", &self.on_middle_click),
            ("on_scroll_up", &self.on_scroll_up),
            ("on_scroll_down", &self.on_scroll_down),
            ("menu", &self.menu),
        ]
        .into_iter()
        .filter(|(_, c)| c.is_some())
        .map(|(k, _)| k)
        .collect()
    }

    /// The click commands set, as the `PluginOp` names them.
    pub fn actions(&self) -> Vec<&'static str> {
        [
            ("click", &self.on_click),
            ("right_click", &self.on_right_click),
            ("middle_click", &self.on_middle_click),
            ("scroll_up", &self.on_scroll_up),
            ("scroll_down", &self.on_scroll_down),
        ]
        .into_iter()
        .filter(|(_, c)| c.as_deref().is_some_and(|c| !c.trim().is_empty()))
        .map(|(k, _)| k)
        .collect()
    }

    pub fn validate(&self) -> Result<(), String> {
        if !valid_plugin_name(&self.name) {
            return Err(format!(
                "custom name {:?}: letters, digits, - and _ only",
                self.name
            ));
        }
        self.validate_program()
    }

    /// The program's own fields (a plugin folder's `[program]` has no name).
    pub fn validate_program(&self) -> Result<(), String> {
        if self.mode == CustomMode::Running
            && let Some(k) = self.commands().first()
        {
            return Err(format!(
                "custom {:?}: {k} with mode = \"running\": a running program gets clicks and picks as messages",
                self.name
            ));
        }
        if self.exec.trim().is_empty() {
            return Err(format!("custom {:?}: exec is empty", self.name));
        }
        if !(1..=86400).contains(&self.interval) {
            return Err(format!(
                "custom {:?}: interval {} is not 1-86400",
                self.name, self.interval
            ));
        }
        Ok(())
    }
}

/// `[[bar.custom]]` as a whole: valid modules, names unique.
pub fn validate_custom(list: &[CustomModule]) -> Result<(), String> {
    let mut seen = std::collections::HashSet::new();
    for m in list {
        m.validate()?;
        if !seen.insert(m.name.as_str()) {
            return Err(format!("custom {:?} is defined twice", m.name));
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn m(t: &str) -> CustomModule {
        toml::from_str(t).unwrap()
    }

    #[test]
    fn defaults_and_actions() {
        let c = m("name = \"vpn\"\nexec = \"x\"\non_click = \"a\"\non_scroll_up = \" \"");
        assert_eq!(c.interval, 5);
        assert_eq!(c.mode, CustomMode::Interval);
        assert_eq!(c.icon, "extension");
        assert_eq!(c.actions(), ["click"]);
        assert!(c.validate().is_ok());
    }

    #[test]
    fn invalid_ones_say_why() {
        let e = |t: &str| m(t).validate().unwrap_err();
        assert!(e("name = \"a b\"\nexec = \"x\"").contains("letters"));
        assert!(e("name = \"a\"").contains("exec is empty"));
        assert!(e("name = \"a\"\nexec = \"x\"\ninterval = 0").contains("1-86400"));
        let two = [
            m("name = \"a\"\nexec = \"x\""),
            m("name = \"a\"\nexec = \"y\""),
        ];
        assert!(validate_custom(&two).unwrap_err().contains("twice"));
        assert!(toml::from_str::<CustomModule>("name = \"a\"\nexce = \"x\"").is_err());
        let run = m("name = \"a\"\nexec = \"x\"\nmode = \"running\"\nmenu = \"m\"");
        assert!(run.validate().unwrap_err().contains("menu with mode"));
    }

    #[test]
    fn running_mode_and_env() {
        let c = m(
            "name = \"a\"\nexec = \"x\"\nmode = \"running\"\nenv = { A = \"1\" }\non_demand = true",
        );
        assert_eq!(c.mode, CustomMode::Running);
        assert_eq!(c.env["A"], "1");
        assert!(c.on_demand && c.validate().is_ok());
    }
}

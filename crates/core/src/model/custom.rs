//! `[[bar.custom]]`: a command module (184 tier 1). Here, not in the
//! plugins crate: the bar checks its `custom:<name>` entries against it.

use serde::{Deserialize, Serialize};

/// How a command module's command runs.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum CustomMode {
    /// Run `exec` every `interval` seconds; its last line is the value.
    #[default]
    Interval,
    /// Run `exec` once and keep it running; every line is a new value.
    Stream,
}

/// One command module: Waybar's `custom` module, drawn by Spectra.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct CustomModule {
    /// Its name: the bar entry `custom:<name>` and its log
    /// `$XDG_STATE_HOME/spectra/plugins/<name>.log`. Letters, digits, `-`
    /// and `_`.
    pub name: String,
    /// The command (`sh -c`). Each line it prints is one value: JSON
    /// `{"text", "icon", "tooltip", "state"}` (`state`: on, off, busy, warn,
    /// error; Waybar's `alt`, `class` and `percentage` are read too), or plain
    /// text. An optional first line `{"version":1}` names the format.
    pub exec: String,
    /// `interval` (default) or `stream`.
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
    }
}

//! `[plugins.<name>]`: a QML plugin's or a process plugin's entry (tiers 2
//! and 3). Command modules are `[[bar.custom]]` (`spectra_core::model::CustomModule`).

use std::collections::BTreeMap;

use serde::Deserialize;

/// One plugin folder and its settings.
#[derive(Deserialize, Clone, Debug, PartialEq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct PluginEntry {
    /// Load it (default true).
    pub enable: bool,
    /// Its folder (with `plugin.toml`); default
    /// `$XDG_CONFIG_HOME/spectra/plugins/<name>`.
    pub src: Option<String>,
    /// Let it import what the lint refuses (`Quickshell.Hyprland`,
    /// `Quickshell.Services.Mpris`, `Quickshell.Services.Notifications`,
    /// `Quickshell.Io`): a guardrail against accidents, not a sandbox.
    pub unsafe_imports: bool,
    /// Its desktop widget's place (a plugin with a `widget` slot shows one
    /// only with this table).
    pub widget: Option<spectra_core::model::PluginWidget>,
    /// Its own settings: `plugin.settings` in QML, `settings` in a process
    /// plugin's `welcome`.
    #[schemars(with = "BTreeMap<String, serde_json::Value>")]
    pub settings: BTreeMap<String, serde_json::Value>,
    /// A process plugin's program (tier 3), run without a shell; wins
    /// over the folder's `plugin.toml` `[process] exec`. A relative path is
    /// taken from the plugin's folder.
    pub exec: Option<String>,
    /// Its arguments.
    pub args: Vec<String>,
    /// Added to its environment.
    pub env: BTreeMap<String, String>,
    /// Start it only while a `plugin:<name>` bar entry places it (default:
    /// it runs while enabled, placed or not, e.g. one that only notifies).
    pub on_demand: bool,
}

impl Default for PluginEntry {
    fn default() -> Self {
        PluginEntry {
            enable: true,
            src: None,
            unsafe_imports: false,
            widget: None,
            settings: BTreeMap::new(),
            exec: None,
            args: Vec::new(),
            env: BTreeMap::new(),
            on_demand: false,
        }
    }
}

/// `[plugins]`: by name.
pub type Plugins = BTreeMap<String, PluginEntry>;

/// Names usable as entries and log files; no clash with a command module.
pub fn validate(
    plugins: &Plugins,
    custom: &[spectra_core::model::CustomModule],
) -> anyhow::Result<()> {
    for name in plugins.keys() {
        if !spectra_core::model::valid_plugin_name(name) {
            anyhow::bail!("plugins.{name:?}: letters, digits, - and _ only");
        }
        if custom.iter().any(|c| &c.name == name) {
            anyhow::bail!("plugins.{name}: a [[bar.custom]] has the same name");
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_and_checks_names() {
        let p: Plugins = toml::from_str(
            "[ws-windows]\nsrc = \"/p\"\n[ws-windows.settings]\nmax = 5\n[radar]\nenable = false\n",
        )
        .unwrap();
        assert_eq!(p["ws-windows"].settings["max"], 5);
        assert!(p["ws-windows"].enable && !p["radar"].enable);
        validate(&p, &[]).unwrap();
        let c = spectra_core::model::CustomModule {
            name: "radar".into(),
            exec: "x".into(),
            ..Default::default()
        };
        assert!(
            validate(&p, &[c])
                .unwrap_err()
                .to_string()
                .contains("same name")
        );
        let bad: Plugins = toml::from_str("[\"a b\"]\n").unwrap();
        assert!(validate(&bad, &[]).is_err());
        assert!(toml::from_str::<Plugins>("[a]\nsrcc = 1\n").is_err());
    }
}

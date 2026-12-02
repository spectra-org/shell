//! `[sharing.picker]` in config.toml.

use anyhow::{Context, bail};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, PartialEq, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Seconds the picker waits for a choice before it cancels, 10-3600
    /// (default 120). xdg-desktop-portal-hyprland has no limit of its own and
    /// handles no other request meanwhile.
    #[schemars(range(min = 10, max = 3600))]
    pub timeout: u64,
    /// Takes the thumbnails again every this many seconds while the picker is
    /// open, 0-60; 0 (default) takes them once, when it opens.
    #[schemars(range(min = 0, max = 60))]
    pub refresh: u64,
    /// Where "Allow restore" starts: `"xdph"` (default: on when xdph's
    /// `allow_token_by_default` is on), `"on"` or `"off"`.
    pub restore: Restore,
    /// When Spectra's picker can't start: `"hyprland"` (default: xdph's own
    /// hyprland-share-picker) or `"cancel"`.
    pub fallback: Fallback,
    /// The section it opens on: `"screens"` (default), `"windows"`,
    /// `"workspaces"` or `"region"`.
    pub section: Section,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            timeout: 120,
            refresh: 0,
            restore: Restore::Xdph,
            fallback: Fallback::Hyprland,
            section: Section::Screens,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum Restore {
    Xdph,
    On,
    Off,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum Fallback {
    Hyprland,
    Cancel,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum Section {
    Screens,
    Windows,
    Workspaces,
    Region,
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        if !(10..=3600).contains(&self.timeout) {
            bail!(
                "sharing.picker: timeout must be 10-3600, got {}",
                self.timeout
            );
        }
        if self.refresh > 60 {
            bail!("sharing.picker: refresh must be 0-60, got {}", self.refresh);
        }
        Ok(())
    }

    /// The restore switch's start, given xdph's `--allow-token`.
    pub fn restore_start(&self, xdph_allows: bool) -> bool {
        match self.restore {
            Restore::Xdph => xdph_allows,
            Restore::On => true,
            Restore::Off => false,
        }
    }

    /// `[sharing.picker]` from a whole config file's text; the default when
    /// the table is missing.
    pub fn from_toml(text: &str) -> anyhow::Result<Config> {
        let root: toml::Table = toml::from_str(text).context("parsing the config")?;
        let Some(table) = root.get("sharing").and_then(|s| s.get("picker")).cloned() else {
            return Ok(Config::default());
        };
        let cfg: Config = table.try_into().context("[sharing.picker]")?;
        cfg.validate()?;
        Ok(cfg)
    }
}

/// The config file (as the daemon's): `SPECTRA_CONFIG`, else
/// `$XDG_CONFIG_HOME/spectra/config.toml`, else `~/.config/spectra/config.toml`.
pub fn path() -> Option<std::path::PathBuf> {
    if let Some(p) = std::env::var_os("SPECTRA_CONFIG").filter(|p| !p.is_empty()) {
        return Some(p.into());
    }
    let base = match std::env::var_os("XDG_CONFIG_HOME") {
        Some(x) if !x.is_empty() => std::path::PathBuf::from(x),
        _ => std::path::PathBuf::from(std::env::var_os("HOME")?).join(".config"),
    };
    Some(base.join("spectra/config.toml"))
}

/// The config and `[monitors] main`; the default (with a note on stderr) when the file is
/// missing or wrong: a picker must open whatever the config says.
pub fn load() -> (Config, Option<String>) {
    let Some(p) = path() else {
        return (Config::default(), None);
    };
    match std::fs::read_to_string(&p) {
        Ok(t) => {
            let cfg = Config::from_toml(&t).unwrap_or_else(|e| {
                eprintln!(
                    "spectra-share-picker: {}: {e:#}; using the defaults",
                    p.display()
                );
                Config::default()
            });
            (cfg, main_monitor(&t))
        }
        Err(_) => (Config::default(), None),
    }
}

/// `[monitors] main`: where the picker opens when Hyprland names no focused
/// monitor.
pub fn main_monitor(text: &str) -> Option<String> {
    let root: toml::Table = toml::from_str(text).ok()?;
    let m = root.get("monitors")?.get("main")?.as_str()?;
    (!m.is_empty()).then(|| m.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn defaults_without_the_table() {
        assert_eq!(Config::from_toml("").unwrap(), Config::default());
        assert_eq!(
            Config::from_toml("[sharing]\nshow_delay_ms = 1\n").unwrap(),
            Config::default()
        );
    }

    #[test]
    fn reads_every_key() {
        let c = Config::from_toml(
            "[sharing.picker]\ntimeout = 60\nrefresh = 5\nrestore = \"off\"\nfallback = \"cancel\"\nsection = \"windows\"\n",
        )
        .unwrap();
        assert_eq!(c.timeout, 60);
        assert_eq!(c.refresh, 5);
        assert_eq!(c.restore, Restore::Off);
        assert_eq!(c.fallback, Fallback::Cancel);
        assert_eq!(c.section, Section::Windows);
    }

    #[test]
    fn refuses_bad_values() {
        for bad in [
            "timeout = 5",
            "timeout = 4000",
            "refresh = 61",
            "restore = \"maybe\"",
            "section = \"tabs\"",
            "typo = 1",
        ] {
            assert!(
                Config::from_toml(&format!("[sharing.picker]\n{bad}\n")).is_err(),
                "{bad}"
            );
        }
    }

    #[test]
    fn main_monitor_from_the_roles() {
        assert_eq!(
            main_monitor("[monitors]\nmain = \"DP-1\"\n").as_deref(),
            Some("DP-1")
        );
        assert_eq!(main_monitor("[monitors]\nmedia = \"DP-2\"\n"), None);
        assert_eq!(main_monitor("bad = = toml"), None);
    }

    #[test]
    fn restore_start() {
        let mut c = Config::default();
        assert!(c.restore_start(true));
        assert!(!c.restore_start(false));
        c.restore = Restore::On;
        assert!(c.restore_start(false));
        c.restore = Restore::Off;
        assert!(!c.restore_start(true));
    }
}

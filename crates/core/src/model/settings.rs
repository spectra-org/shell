//! The settings window (178): the shell draws it; the daemon only passes
//! `spectra settings [page]` and the launcher rows on to it.

use serde::{Deserialize, Serialize};

/// The pages `spectra settings <page>` names. `accounts`: the first app's
/// account page.
pub const SETTINGS_PAGES: [&str; 11] = [
    "wifi",
    "bluetooth",
    "devices",
    "fingerprints",
    "accounts",
    "music",
    "calendar",
    "home",
    "nextcloud",
    "vault",
    "about",
];

/// `state.settings`.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct SettingsOpen {
    /// Bumped with every ask to open the window.
    pub open: u32,
    /// The page the last ask named (none: the page it was on).
    pub page: Option<String>,
    /// What the About page shows.
    #[serde(default)]
    pub about: SettingsAbout,
    /// The keys config.toml sets (nested as in the file; accounts and
    /// sign-in keys left out): the read-only rows show these, else the
    /// option's default.
    #[serde(default)]
    pub config: serde_json::Value,
}

/// Settings › About: the daemon's version and the config file it read.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct SettingsAbout {
    /// The daemon's version.
    pub version: String,
    /// The config file, `~` for the home directory ("" without one).
    pub config: String,
    /// Where it comes from: `nix` (a link into the Nix store: home-manager's),
    /// `file` (written by hand), `none` (no file: the defaults).
    pub source: String,
}

crate::part!(SettingsOpen = "settings");

impl SettingsOpen {
    /// An ask to open at `page`; an unknown page opens where it was.
    pub fn ask(&mut self, page: Option<String>) {
        self.open = self.open.wrapping_add(1);
        self.page = page.filter(|p| SETTINGS_PAGES.contains(&p.as_str()));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_ask_bumps_and_keeps_known_pages_only() {
        let mut s = SettingsOpen::default();
        s.ask(Some("wifi".into()));
        assert_eq!((s.open, s.page.as_deref()), (1, Some("wifi")));
        s.ask(Some("nope".into()));
        assert_eq!((s.open, s.page.as_deref()), (2, None));
        s.ask(None);
        assert_eq!((s.open, s.page.as_deref()), (3, None));
        s.open = u32::MAX;
        s.ask(None);
        assert_eq!(s.open, 0);
    }

    #[test]
    fn state_shape() {
        let v = serde_json::to_value(SettingsOpen::default()).unwrap();
        assert_eq!(
            v,
            serde_json::json!({"open": 0, "page": null, "about": {"version": "", "config": "", "source": ""}, "config": null})
        );
    }
}

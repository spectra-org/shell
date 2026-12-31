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
    "plugins",
];

/// `state.settings_window` (`state.settings` is the rules' resolved settings).
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct SettingsOpen {
    /// Bumped with every ask to open the window.
    pub open: u32,
    /// The page the last ask named (none: the page it was on).
    pub page: Option<String>,
    /// Where config.toml comes from: `nix` (a link into the Nix store:
    /// home-manager's), `file` (written by hand), `none` (the defaults).
    /// The read-only rows name an option by it (Nix or TOML).
    #[serde(default)]
    pub source: String,
    /// The keys config.toml sets (nested as in the file; accounts and
    /// sign-in keys left out): the read-only rows show these, else the
    /// option's default.
    #[serde(default)]
    pub config: serde_json::Value,
}

crate::part!(SettingsOpen = "settings_window");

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
        s.ask(Some("about".into()));
        assert_eq!(s.page, None);
        s.open = 2;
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
            serde_json::json!({"open": 0, "page": null, "source": "", "config": null})
        );
    }
}

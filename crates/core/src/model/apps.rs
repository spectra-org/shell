use serde::{Deserialize, Serialize};

/// What the shell shows of an app that has no account yet: nothing
/// (`hide`, the default; the welcome is where you connect) or a quiet
/// "Connect" state whose click opens the app's Add account (`connect`).
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum NoAccount {
    #[default]
    Hide,
    Connect,
}

/// The shell's side of one app, `[apps.<app>]`.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(default, deny_unknown_fields)]
pub struct AppShell {
    /// With no account: its bar entry and desktop widget are hidden
    /// (`hide`) or show a quiet "Connect" that opens Add account (`connect`).
    pub no_account: NoAccount,
}

/// `[apps]`: how the shell hosts the apps (the apps' own settings are in
/// `[music]`, `[calendar]`, `[home]` and `[nextcloud]`).
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(default, deny_unknown_fields)]
pub struct AppsInfo {
    /// The music app (its widget, `[music] place = "widget"`).
    pub music: AppShell,
    /// The calendar app (its widget).
    pub calendar: AppShell,
    /// The home app (its bar entry and widget).
    pub home: AppShell,
    /// The nextcloud app (its bar entry; `connect` shows the entry's sign-in).
    pub nextcloud: AppShell,
}

crate::part!(AppsInfo = "apps");

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hide_by_default_connect_per_app() {
        let a: AppsInfo = toml::from_str("").unwrap();
        assert_eq!(a, AppsInfo::default());
        assert_eq!(a.home.no_account, NoAccount::Hide);
        let a: AppsInfo = toml::from_str("[home]\nno_account = \"connect\"\n").unwrap();
        assert_eq!(a.home.no_account, NoAccount::Connect);
        assert_eq!(a.music.no_account, NoAccount::Hide);
    }

    #[test]
    fn unknown_keys_and_values_fail() {
        assert!(toml::from_str::<AppsInfo>("[files]\nno_account = \"hide\"\n").is_err());
        assert!(toml::from_str::<AppsInfo>("[music]\nno_account = \"show\"\n").is_err());
        assert!(toml::from_str::<AppsInfo>("[music]\nnoaccount = \"hide\"\n").is_err());
    }

    #[test]
    fn state_shape() {
        let mut a = AppsInfo::default();
        a.calendar.no_account = NoAccount::Connect;
        assert_eq!(
            serde_json::to_value(a).unwrap(),
            serde_json::json!({
                "music": {"no_account": "hide"},
                "calendar": {"no_account": "connect"},
                "home": {"no_account": "hide"},
                "nextcloud": {"no_account": "hide"}
            })
        );
    }
}

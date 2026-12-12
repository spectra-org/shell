//! The settings window's opener (178): `spectra settings [page]` and the
//! launcher rows ask, `state.settings` tells the shell. The window and its
//! pages are the shell's; nothing else of it passes the daemon.

use spectra_core::bus::{Bus, Event};
use std::path::Path;

use spectra_core::model::{SettingsAbout, SettingsOpen};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;

/// Runs until the bus closes; subscribed at the call.
/// `set`: the keys config.toml sets (Config::set).
pub fn run(bus: Bus, set: &toml::Table) -> impl Future<Output = anyhow::Result<()>> + use<> {
    let mut rx = bus.subscribe();
    let config = shown(set);
    async move {
        let mut s = SettingsOpen {
            config,
            about: about(
                env!("CARGO_PKG_VERSION"),
                crate::config::path().as_deref(),
                std::env::var_os("HOME").as_deref().map(Path::new),
            ),
            ..Default::default()
        };
        // In the first state, so the shell knows the count before an ask.
        bus.publish(Event::slice(s.clone()));
        loop {
            match rx.recv().await {
                Ok(Event::Client(ClientMsg::Settings { page })) => {
                    s.ask(page);
                    bus.publish(Event::slice(s.clone()));
                }
                Ok(_) => {}
                Err(RecvError::Lagged(n)) => eprintln!("settings: bus lagged, skipped {n} events"),
                Err(RecvError::Closed) => return Ok(()),
            }
        }
    }
}

/// What the read-only rows may show of the file: everything but accounts
/// and sign-in keys (users, servers, password files and commands), which
/// stay out of the state.
fn shown(set: &toml::Table) -> serde_json::Value {
    fn keep(key: &str) -> bool {
        const SECRET: [&str; 7] = [
            "accounts", "password", "token", "secret", "username", "api_key", "url",
        ];
        !SECRET.iter().any(|s| key.contains(s))
    }
    fn walk(v: &toml::Value) -> serde_json::Value {
        match v {
            toml::Value::Table(t) => serde_json::Value::Object(
                t.iter()
                    .filter(|(k, _)| keep(k))
                    .map(|(k, v)| (k.clone(), walk(v)))
                    .collect(),
            ),
            toml::Value::Array(a) => a.iter().map(walk).collect(),
            other => serde_json::to_value(other).unwrap_or_default(),
        }
    }
    walk(&toml::Value::Table(set.clone()))
}

/// The About page's facts: `path` shown with `~` for `home`, and whether
/// it is home-manager's (a link into the Nix store), a file, or missing.
fn about(version: &str, path: Option<&Path>, home: Option<&Path>) -> SettingsAbout {
    let Some(path) = path else {
        return SettingsAbout {
            version: version.into(),
            source: "none".into(),
            ..Default::default()
        };
    };
    let shown = match home
        .filter(|h| !h.as_os_str().is_empty())
        .and_then(|h| path.strip_prefix(h).ok())
    {
        Some(rest) => Path::new("~").join(rest).display().to_string(),
        None => path.display().to_string(),
    };
    let source = match std::fs::symlink_metadata(path) {
        Err(_) => "none",
        Ok(m) if m.file_type().is_symlink() => {
            match std::fs::canonicalize(path).or_else(|_| std::fs::read_link(path)) {
                Ok(t) if t.starts_with("/nix/store") => "nix",
                _ => "file",
            }
        }
        Ok(_) => "file",
    };
    SettingsAbout {
        version: version.into(),
        config: shown,
        source: source.into(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn about_names_the_file_and_where_it_comes_from() {
        let t = tempfile::tempdir().unwrap();
        let home = t.path();
        let dir = home.join(".config/spectra");
        std::fs::create_dir_all(&dir).unwrap();
        let cfg = dir.join("config.toml");
        let a = about("1.2.3", Some(&cfg), Some(home));
        assert_eq!(
            (a.version.as_str(), a.config.as_str(), a.source.as_str()),
            ("1.2.3", "~/.config/spectra/config.toml", "none")
        );
        std::fs::write(&cfg, "").unwrap();
        assert_eq!(about("1", Some(&cfg), Some(home)).source, "file");
        std::fs::remove_file(&cfg).unwrap();
        std::os::unix::fs::symlink("/nix/store/x-home-manager-files/config.toml", &cfg).unwrap();
        assert_eq!(about("1", Some(&cfg), Some(home)).source, "nix");
        let other = home.join("x.toml");
        std::fs::write(&other, "").unwrap();
        std::fs::remove_file(&cfg).unwrap();
        std::os::unix::fs::symlink(&other, &cfg).unwrap();
        assert_eq!(about("1", Some(&cfg), Some(home)).source, "file");
        let elsewhere = about("1", Some(Path::new("/etc/spectra.toml")), Some(home));
        assert_eq!(elsewhere.config, "/etc/spectra.toml");
        let none = about("1", None, None);
        assert_eq!((none.config.as_str(), none.source.as_str()), ("", "none"));
    }

    #[test]
    fn the_rows_see_the_file_without_accounts_or_sign_ins() {
        let set: toml::Table = toml::from_str(
            "[theme]\nscheme = \"x\"\n[music]\nlook = \"app\"\n[[music.accounts]]\nurl = \"https://h\"\n[weather]\napi_key_file = \"/k\"\n[bar]\nentries = [\"clock\"]\n",
        )
        .unwrap();
        assert_eq!(
            shown(&set),
            serde_json::json!({"theme": {"scheme": "x"}, "music": {"look": "app"}, "weather": {}, "bar": {"entries": ["clock"]}})
        );
    }

    #[spectra_core::rt::test]
    async fn an_ask_is_published() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let task = spectra_core::rt::spawn(run(bus.clone(), &toml::Table::new()));
        bus.publish(Event::Client(ClientMsg::Settings {
            page: Some("about".into()),
        }));
        let first = loop {
            if let Event::Slice(sl) = rx.recv().await.unwrap() {
                break sl;
            }
        };
        let first = first.get::<SettingsOpen>().unwrap();
        assert_eq!(
            (first.open, &first.about.version[..]),
            (0, env!("CARGO_PKG_VERSION"))
        );
        let got = loop {
            if let Event::Slice(sl) = rx.recv().await.unwrap() {
                break sl;
            }
        };
        assert_eq!(
            got.get::<SettingsOpen>(),
            Some(&SettingsOpen {
                open: 1,
                page: Some("about".into()),
                about: first.about.clone(),
                config: serde_json::json!({}),
            })
        );
        task.abort();
    }
}

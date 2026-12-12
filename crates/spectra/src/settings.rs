//! The settings window's opener (178): `spectra settings [page]` and the
//! launcher rows ask, `state.settings` tells the shell. The window and its
//! pages are the shell's; nothing else of it passes the daemon.

use spectra_core::bus::{Bus, Event};
use std::path::Path;

use spectra_core::model::{SettingsAbout, SettingsOpen};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;

/// Runs until the bus closes; subscribed at the call.
pub fn run(bus: Bus) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut s = SettingsOpen {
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

    #[spectra_core::rt::test]
    async fn an_ask_is_published() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let task = spectra_core::rt::spawn(run(bus.clone()));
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
            })
        );
        task.abort();
    }
}

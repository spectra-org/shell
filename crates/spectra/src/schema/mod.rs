//! The config schema (107): one source of truth for every config file.
//! The Rust config types derive `schemars::JsonSchema`; their doc comments,
//! serde names, defaults and ranges become a JSON Schema per file
//! (`spectra config schema`), and [`nix`] turns that into typed
//! home-manager options (`nix/options/generated/`, checked in; the test
//! `tests/nix_options.rs` fails when they drift).

pub mod index;
pub mod kinds;
pub mod nix;

use schemars::generate::SchemaSettings;
use serde_json::Value;

/// A config file Spectra or one of its apps reads (`spectra` = config.toml,
/// the others the apps' own files).
#[derive(Clone, Copy, Debug, PartialEq, Eq, clap::ValueEnum)]
pub enum File {
    /// `~/.config/spectra/config.toml`.
    Spectra,
    /// `music.toml` (the `[music]` keys at the top level).
    Music,
    /// `calendar.toml`.
    Calendar,
    /// `home.toml`.
    Home,
    /// `vault.toml` (105).
    Vault,
    /// `theming.toml` (116).
    Theming,
    /// `files.toml` (153).
    Files,
    /// `connect.toml` (170).
    Connect,
    /// `nextcloud.toml` (174).
    Nextcloud,
}

impl File {
    pub const ALL: [File; 9] = [
        File::Spectra,
        File::Music,
        File::Calendar,
        File::Home,
        File::Vault,
        File::Theming,
        File::Files,
        File::Connect,
        File::Nextcloud,
    ];

    pub fn name(self) -> &'static str {
        match self {
            File::Spectra => "spectra",
            File::Music => "music",
            File::Calendar => "calendar",
            File::Home => "home",
            File::Vault => "vault",
            File::Theming => "theming",
            File::Files => "files",
            File::Connect => "connect",
            File::Nextcloud => "nextcloud",
        }
    }

    pub fn parse(s: &str) -> Option<File> {
        File::ALL.into_iter().find(|f| f.name() == s)
    }
}

/// The JSON Schema (draft 2020-12) of `file`, every type in `$defs`.
pub fn json(file: File) -> Value {
    let settings = SchemaSettings::draft2020_12();
    let generator = settings.into_generator();
    let schema = match file {
        File::Spectra => generator.into_root_schema_for::<crate::config::Config>(),
        File::Music => generator.into_root_schema_for::<spectra_music_core::Config>(),
        File::Calendar => generator.into_root_schema_for::<spectra_calendar_core::Config>(),
        File::Home => generator.into_root_schema_for::<spectra_home_core::Config>(),
        File::Vault => generator.into_root_schema_for::<spectra_vault_core::config::Config>(),
        File::Theming => generator.into_root_schema_for::<spectra_theming_core::Config>(),
        File::Files => generator.into_root_schema_for::<spectra_files_core::Config>(),
        File::Connect => generator.into_root_schema_for::<spectra_connect_core::Config>(),
        File::Nextcloud => generator.into_root_schema_for::<spectra_nextcloud_core::Config>(),
    };
    let mut v = schema.to_value();
    // An app's own file turns it on unless `enable = false` (the loaders
    // insert `enable = true`); the type's default is config.toml's (off).
    if file != File::Spectra
        && let Some(e) = v.pointer_mut("/properties/enable")
    {
        e["default"] = Value::Bool(true);
    }
    if let Some(home) = std::env::var("HOME").ok().filter(|h| h.len() > 1) {
        untilde(&mut v, home.trim_end_matches('/'));
    }
    v
}

/// Loads and validates `path` as `file` the way the daemon or the app does
/// (ranges, names, URLs): the home-manager module runs this at build time.
/// Returns the warnings (unknown entries, 094).
pub fn check(file: File, path: &std::path::Path) -> anyhow::Result<Vec<String>> {
    let p = path.to_path_buf();
    match file {
        File::Spectra => {
            anyhow::ensure!(path.is_file(), "{} does not exist", path.display());
            let cfg = crate::config::load_from(path)?;
            let mut w = cfg.warnings.clone();
            let c = crate::features::compiled(cfg)?;
            w.extend(c.warnings);
            w.extend(c.privacy.iter().map(|p| format!("privacy: {p}")));
            Ok(w)
        }
        File::Music => {
            spectra_music_core::config::load(&spectra_music_core::config::Source::App(p))?;
            Ok(Vec::new())
        }
        File::Calendar => {
            spectra_calendar_core::config::load(&spectra_calendar_core::config::Source::App(p))?;
            Ok(Vec::new())
        }
        File::Home => {
            spectra_home_core::config::load(&spectra_home_core::config::Source::App(p))?;
            Ok(Vec::new())
        }
        File::Vault => {
            let c = spectra_vault_core::config::load(&spectra_vault_core::config::Source::App(p))?;
            Ok(c.warnings())
        }
        File::Theming => {
            spectra_theming_core::config::load(&spectra_theming_core::config::Source::App(p))?;
            Ok(Vec::new())
        }
        File::Files => {
            spectra_files_core::config::load(&spectra_files_core::config::Source::App(p))?;
            Ok(Vec::new())
        }
        File::Connect => {
            spectra_connect_core::config::load(&spectra_connect_core::config::Source::App(p))?;
            Ok(Vec::new())
        }
        File::Nextcloud => {
            spectra_nextcloud_core::config::load(&spectra_nextcloud_core::config::Source::App(p))?;
            Ok(Vec::new())
        }
    }
}

/// Defaults under the home directory (`~/Pictures/Screenshots` expanded
/// while loading) back to `~/…`, so the schema is the same on every machine.
fn untilde(v: &mut Value, home: &str) {
    match v {
        Value::String(s) => {
            if let Some(rest) = s.strip_prefix(home).filter(|r| r.starts_with('/')) {
                *s = format!("~{rest}");
            }
        }
        Value::Array(a) => a.iter_mut().for_each(|x| untilde(x, home)),
        Value::Object(m) => m.values_mut().for_each(|x| untilde(x, home)),
        _ => {}
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_file_has_an_object_schema() {
        for f in File::ALL {
            let s = json(f);
            assert_eq!(s["type"], "object", "{f:?}");
            assert!(s["properties"].as_object().is_some_and(|p| !p.is_empty()));
        }
        let s = json(File::Spectra);
        for section in ["bar", "lock", "music", "calendar", "home", "weather"] {
            assert!(s["properties"].get(section).is_some(), "{section}");
        }
        assert!(
            s["properties"].get("warnings").is_none(),
            "skipped fields stay out"
        );
        for f in [
            File::Music,
            File::Calendar,
            File::Home,
            File::Vault,
            File::Theming,
            File::Files,
            File::Connect,
            File::Nextcloud,
        ] {
            let e = &json(f)["properties"]["enable"];
            assert_eq!(e["default"], true, "{f:?}: on in its own file");
            assert!(e["description"].as_str().is_some(), "{f:?}");
        }
    }
}

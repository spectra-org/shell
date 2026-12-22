//! `plugin.toml`: a plugin folder's name, version, api and its two parts,
//! `[program]` (what runs) and `[look]` (its QML files), at least one.

use std::collections::BTreeMap;
use std::path::Path;

use serde::Deserialize;
use spectra_core::model::{CustomModule, Health};

/// The plugin api this shell speaks: major 1, minors up to this one.
pub const API_MAJOR: u32 = 1;
pub const API_MINOR: u32 = 2;

/// The slots of api 1: `window` and `settings` since 1.2.
pub const SLOTS: &[&str] = &["bar", "popout", "widget", "window", "settings"];

/// `[window]`: the plugin's say over its window (Spectra draws the frame).
#[derive(Deserialize, Clone, Debug, Default, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct WindowSpec {
    pub title: String,
    pub icon: String,
    pub size: Option<[u32; 2]>,
}

/// Why a plugin can't load: its health (`Stopped` or `Incompatible`) and
/// the reason Settings shows.
#[derive(Clone, Debug, PartialEq)]
pub struct Problem {
    pub health: Health,
    pub reason: String,
}

impl Problem {
    pub fn stopped(reason: impl Into<String>) -> Problem {
        Problem {
            health: Health::Stopped,
            reason: reason.into(),
        }
    }
    pub fn incompatible(reason: impl Into<String>) -> Problem {
        Problem {
            health: Health::Incompatible,
            reason: reason.into(),
        }
    }
}

/// `api = 1`, `api = "1"` or `api = "1.2"`.
#[derive(Deserialize, Clone, Debug, PartialEq)]
#[serde(untagged)]
enum ApiField {
    Int(u32),
    Text(String),
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Raw {
    name: String,
    version: String,
    #[serde(default)]
    description: String,
    api: ApiField,
    program: Option<CustomModule>,
    #[serde(default)]
    look: BTreeMap<String, String>,
    #[serde(default)]
    settings: crate::settings::Schema,
    #[serde(default)]
    commands: Vec<crate::commands::CommandSpec>,
    window: Option<WindowSpec>,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Manifest {
    pub name: String,
    pub version: String,
    pub description: String,
    /// As written (`1`, `1.2`).
    pub api: String,
    /// `[program]`: what runs (its `name` is the plugin's).
    pub program: Option<CustomModule>,
    /// `[look]`: slot -> its QML file, relative to the folder; empty: no look.
    pub look: BTreeMap<String, String>,
    /// `[settings.<key>]`: the settings it declares (185).
    pub settings: crate::settings::Schema,
    /// `[[commands]]`: its launcher commands.
    pub commands: Vec<crate::commands::CommandSpec>,
    /// `[window]`.
    pub window: WindowSpec,
}

/// `(major, minor)` of an api string; `1` is `1.0`.
pub fn parse_api(s: &str) -> Option<(u32, u32)> {
    let mut it = s.trim().splitn(2, '.');
    let major = it.next()?.parse().ok()?;
    let minor = match it.next() {
        Some(m) => m.parse().ok()?,
        None => 0,
    };
    Some((major, minor))
}

/// The plugin may load: same major, a minor this shell has.
pub fn api_fits(major: u32, minor: u32) -> bool {
    major == API_MAJOR && minor <= API_MINOR
}

impl Manifest {
    /// Reads and checks `<dir>/plugin.toml`; `name` is the config's name.
    pub fn read(dir: &Path, name: &str) -> Result<Manifest, Problem> {
        let path = dir.join("plugin.toml");
        let text = std::fs::read_to_string(&path).map_err(|e| {
            if e.kind() == std::io::ErrorKind::NotFound && !dir.exists() {
                Problem::stopped(format!("no folder {}", dir.display()))
            } else {
                Problem::stopped(format!("can't read {}: {e}", path.display()))
            }
        })?;
        Manifest::parse(&text, name)
    }

    pub fn parse(text: &str, name: &str) -> Result<Manifest, Problem> {
        let raw: Raw = toml::from_str(text).map_err(|e| {
            let mut why = format!("plugin.toml: {}", e.message());
            if ["`kind`", "`slots`", "`process`"].iter().any(|k| why.contains(k)) {
                why += " ([program] and [look] replace kind, [slots] and [process]: docs/plugins/README.md)";
            }
            Problem::stopped(why)
        })?;
        if raw.name != name {
            return Err(Problem::stopped(format!(
                "plugin.toml names {:?}, the config {name:?}",
                raw.name
            )));
        }
        let api = match raw.api {
            ApiField::Int(n) => n.to_string(),
            ApiField::Text(s) => s,
        };
        let Some((major, minor)) = parse_api(&api) else {
            return Err(Problem::stopped(format!(
                "plugin.toml: api {api:?} is not a version"
            )));
        };
        if !api_fits(major, minor) {
            return Err(Problem::incompatible(format!(
                "needs api {api}; this Spectra has {API_MAJOR}.{API_MINOR}"
            )));
        }
        if raw.program.is_none() && raw.look.is_empty() {
            return Err(Problem::stopped(
                "plugin.toml: neither [program] nor [look]: a plugin needs one",
            ));
        }
        if let Some(s) = raw.look.keys().find(|s| !SLOTS.contains(&s.as_str())) {
            return Err(Problem::incompatible(format!(
                "look.{s} is not in api {API_MAJOR}.{API_MINOR} ({})",
                SLOTS.join(", ")
            )));
        }
        if raw.look.contains_key("popout") && !raw.look.contains_key("bar") {
            return Err(Problem::stopped("a popout opens from a bar slot: add one"));
        }
        if raw.window.is_some() && !raw.look.contains_key("window") {
            return Err(Problem::stopped(
                "plugin.toml: [window] needs [look] window",
            ));
        }
        let slots: Vec<&str> = raw.look.keys().map(String::as_str).collect();
        let parts = crate::commands::Parts {
            program: raw.program.is_some(),
            menu: raw.program.as_ref().is_some_and(|p| {
                p.menu.is_some() || p.mode == spectra_core::model::CustomMode::Running
            }),
            slots: &slots,
        };
        crate::commands::validate(&raw.commands, &parts)
            .map_err(|e| Problem::stopped(format!("plugin.toml: {e}")))?;
        crate::settings::validate(&raw.settings)
            .map_err(|e| Problem::stopped(format!("plugin.toml: {e}")))?;
        let program = match raw.program {
            Some(mut p) => {
                if !p.name.is_empty() {
                    return Err(Problem::stopped(
                        "plugin.toml: [program] has no name (the plugin's is used)",
                    ));
                }
                p.name = raw.name.clone();
                p.validate_program()
                    .map_err(|e| Problem::stopped(format!("[program]: {e}")))?;
                Some(p)
            }
            None => None,
        };
        Ok(Manifest {
            name: raw.name,
            version: raw.version,
            description: raw.description,
            api,
            program,
            look: raw.look,
            settings: raw.settings,
            commands: raw.commands,
            window: raw.window.unwrap_or_default(),
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::CustomMode;

    const GOOD: &str = "name = \"ws\"\nversion = \"0.1.0\"\napi = \"1\"\n\
                        [look]\nbar = \"Bar.qml\"\npopout = \"Popout.qml\"\n";

    #[test]
    fn reads_a_look() {
        let m = Manifest::parse(GOOD, "ws").unwrap();
        assert_eq!(m.api, "1");
        assert_eq!(m.look["bar"], "Bar.qml");
        assert!(m.program.is_none());
        let int = GOOD.replace("api = \"1\"", "api = 1");
        assert_eq!(Manifest::parse(&int, "ws").unwrap().api, "1");
    }

    #[test]
    fn reads_a_program_and_both() {
        let prog = "name = \"p\"\nversion = \"1\"\napi = \"1.1\"\n\
                    [program]\nexec = \"./p\"\nmode = \"running\"\n";
        let m = Manifest::parse(prog, "p").unwrap();
        let p = m.program.unwrap();
        assert_eq!((p.name.as_str(), p.mode), ("p", CustomMode::Running));
        assert!(m.look.is_empty());
        let both = format!("{prog}[look]\nbar = \"Bar.qml\"\n");
        let m = Manifest::parse(&both, "p").unwrap();
        assert!(m.program.is_some() && m.look.contains_key("bar"));
        let every = "name = \"g\"\nversion = \"1\"\napi = 1\n[program]\nexec = \"./g status\"\ninterval = 30\nmenu = \"./g menu\"\n";
        let p = Manifest::parse(every, "g").unwrap().program.unwrap();
        assert_eq!((p.mode, p.interval), (CustomMode::Interval, 30));
    }

    #[test]
    fn api_versions() {
        assert_eq!(parse_api("1"), Some((1, 0)));
        assert_eq!(parse_api("1.2"), Some((1, 2)));
        assert_eq!(parse_api("x"), None);
        assert!(api_fits(1, 0) && api_fits(1, 1));
        assert!(!api_fits(1, API_MINOR + 1), "a newer minor");
        assert!(!api_fits(2, 0));
        let p = |api: &str| Manifest::parse(&GOOD.replace("\"1\"", api), "ws").unwrap_err();
        let two = p("\"2\"");
        assert_eq!(two.health, Health::Incompatible);
        assert_eq!(two.reason, "needs api 2; this Spectra has 1.2");
        assert_eq!(p("\"1.9\"").health, Health::Incompatible);
        assert_eq!(p("\"one\"").health, Health::Stopped);
    }

    #[test]
    fn refuses_bad_manifests() {
        let e = |t: &str| Manifest::parse(t, "ws").unwrap_err();
        assert!(
            Manifest::parse(GOOD, "other")
                .unwrap_err()
                .reason
                .contains("names \"ws\"")
        );
        assert!(e("name = \"ws\"").reason.starts_with("plugin.toml:"));
        let launcher = GOOD.replace("bar = ", "launcher = ");
        assert_eq!(e(&launcher).health, Health::Incompatible);
        let nobar = "name = \"ws\"\nversion = \"1\"\napi = 1\n[look]\npopout = \"P.qml\"\n";
        assert!(e(nobar).reason.contains("bar slot"));
        let none = "name = \"ws\"\nversion = \"1\"\napi = 1\n";
        assert!(e(none).reason.contains("neither [program] nor [look]"));
        let empty = "name = \"ws\"\nversion = \"1\"\napi = 1\n[program]\nexec = \" \"\n";
        assert!(e(empty).reason.contains("exec is empty"));
        let named =
            "name = \"ws\"\nversion = \"1\"\napi = 1\n[program]\nname = \"x\"\nexec = \"y\"\n";
        assert!(e(named).reason.contains("has no name"));
    }

    #[test]
    fn the_old_kinds_say_what_replaced_them() {
        let old =
            "name = \"ws\"\nversion = \"1\"\napi = 1\nkind = \"qml\"\n[slots]\nbar = \"Bar.qml\"\n";
        let e = Manifest::parse(old, "ws").unwrap_err();
        assert_eq!(e.health, Health::Stopped);
        assert!(
            e.reason.contains("[program] and [look] replace kind"),
            "{}",
            e.reason
        );
    }

    #[test]
    fn a_missing_folder_says_so() {
        let d = tempfile::tempdir().unwrap();
        let e = Manifest::read(&d.path().join("gone"), "ws").unwrap_err();
        assert!(e.reason.starts_with("no folder"), "{e:?}");
        let e = Manifest::read(d.path(), "ws").unwrap_err();
        assert!(e.reason.starts_with("can't read"), "{e:?}");
    }
}

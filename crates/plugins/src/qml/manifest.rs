//! `plugin.toml`: a plugin folder's name, version, api, kind and slots.

use std::collections::BTreeMap;
use std::path::Path;

use serde::Deserialize;
use spectra_core::model::Health;

/// The plugin api this shell speaks: major 1, minors up to this one.
pub const API_MAJOR: u32 = 1;
pub const API_MINOR: u32 = 0;

/// The slots of api 1.
pub const SLOTS: &[&str] = &["bar", "popout", "widget"];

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
    kind: String,
    #[serde(default)]
    slots: BTreeMap<String, String>,
}

/// What a plugin is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Qml,
    /// Tier 3: a service with its own socket.
    Process,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Manifest {
    pub name: String,
    pub version: String,
    pub description: String,
    /// As written (`1`, `1.2`).
    pub api: String,
    pub kind: Kind,
    /// Slot -> its entry file, relative to the folder.
    pub slots: BTreeMap<String, String>,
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
// API_MINOR is 0 for now; the check is for the minors to come.
#[allow(clippy::absurd_extreme_comparisons)]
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
        let raw: Raw = toml::from_str(text)
            .map_err(|e| Problem::stopped(format!("plugin.toml: {}", e.message())))?;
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
        let kind = match raw.kind.as_str() {
            "qml" => Kind::Qml,
            "process" => Kind::Process,
            k => return Err(Problem::incompatible(format!("unknown kind {k:?}"))),
        };
        if kind == Kind::Qml {
            if raw.slots.is_empty() {
                return Err(Problem::stopped("plugin.toml: no slots"));
            }
            if let Some(s) = raw.slots.keys().find(|s| !SLOTS.contains(&s.as_str())) {
                return Err(Problem::incompatible(format!(
                    "slot {s:?} is not in api {API_MAJOR}.{API_MINOR} (bar, popout, widget)"
                )));
            }
            if raw.slots.contains_key("popout") && !raw.slots.contains_key("bar") {
                return Err(Problem::stopped("a popout opens from a bar slot: add one"));
            }
        }
        Ok(Manifest {
            name: raw.name,
            version: raw.version,
            description: raw.description,
            api,
            kind,
            slots: raw.slots,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const GOOD: &str = "name = \"ws\"\nversion = \"0.1.0\"\napi = \"1\"\nkind = \"qml\"\n\
                        [slots]\nbar = \"Bar.qml\"\npopout = \"Popout.qml\"\n";

    #[test]
    fn reads_a_qml_manifest() {
        let m = Manifest::parse(GOOD, "ws").unwrap();
        assert_eq!(m.kind, Kind::Qml);
        assert_eq!(m.api, "1");
        assert_eq!(m.slots["bar"], "Bar.qml");
        let int = GOOD.replace("api = \"1\"", "api = 1");
        assert_eq!(Manifest::parse(&int, "ws").unwrap().api, "1");
        let proc = "name = \"p\"\nversion = \"1\"\napi = \"1.0\"\nkind = \"process\"\n";
        assert_eq!(Manifest::parse(proc, "p").unwrap().kind, Kind::Process);
    }

    #[test]
    fn api_versions() {
        assert_eq!(parse_api("1"), Some((1, 0)));
        assert_eq!(parse_api("1.2"), Some((1, 2)));
        assert_eq!(parse_api("x"), None);
        assert!(api_fits(1, 0));
        assert!(!api_fits(1, API_MINOR + 1), "a newer minor");
        assert!(!api_fits(2, 0));
        let p = |api: &str| Manifest::parse(&GOOD.replace("\"1\"", api), "ws").unwrap_err();
        let two = p("\"2\"");
        assert_eq!(two.health, Health::Incompatible);
        assert_eq!(two.reason, "needs api 2; this Spectra has 1.0");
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
        assert!(
            e(&GOOD.replace("kind", "kinds"))
                .reason
                .starts_with("plugin.toml:")
        );
        assert_eq!(
            e(&GOOD.replace("\"qml\"", "\"lua\"")).health,
            Health::Incompatible
        );
        let launcher = GOOD.replace("bar = ", "launcher = ");
        assert_eq!(e(&launcher).health, Health::Incompatible);
        let nobar = "name = \"ws\"\nversion = \"1\"\napi = 1\nkind = \"qml\"\n[slots]\npopout = \"P.qml\"\n";
        assert!(e(nobar).reason.contains("bar slot"));
        let none = "name = \"ws\"\nversion = \"1\"\napi = 1\nkind = \"qml\"\n";
        assert!(e(none).reason.contains("no slots"));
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

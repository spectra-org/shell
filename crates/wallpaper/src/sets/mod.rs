//! Wallpaper sets (128): a name plus one picture per monitor, applied as one
//! pick per monitor. Saved sets live in the picks file, declared ones in
//! `[[wallpaper.sets]]` (they win on a name clash).

mod held;
mod ops;
pub mod place;

pub use held::HeldBefore;

use std::path::Path;

use serde::{Deserialize, Serialize};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Monitor, Roles, SetPicture, WallpaperSet};
use spectra_core::protocol::{ClientMsg, SetOp};

use crate::{Config, Picks};

/// One picture of a saved set.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq, Eq, schemars::JsonSchema)]
pub struct SavedPicture {
    /// A position role (`main`, `left-of-main`, …) or a stable monitor id.
    pub monitor: String,
    /// Absolute.
    pub path: String,
}

/// A set saved from the picker or the CLI.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq, Eq, schemars::JsonSchema)]
pub struct SavedSet {
    pub name: String,
    /// Left to right.
    pub pictures: Vec<SavedPicture>,
    #[serde(default)]
    pub seed: Option<String>,
}

/// A set as the daemon uses it, saved or declared, paths absolute.
#[derive(Debug, Clone, PartialEq)]
pub struct Set {
    pub name: String,
    pub config: bool,
    pub pictures: Vec<SetPicture>,
    pub seed: Option<String>,
}

/// Sort rank of a declared set's monitor keys: left to right, other specs last.
fn rank(spec: &str) -> usize {
    place::POSITIONS_LEFT_TO_RIGHT
        .iter()
        .position(|p| *p == spec)
        .unwrap_or(place::POSITIONS_LEFT_TO_RIGHT.len())
}

/// Every set: the config's, then the saved ones whose name the config
/// doesn't use, sorted by name.
pub fn all(cfg: &Config, picks: &Picks) -> Vec<Set> {
    let mut out: Vec<Set> = cfg
        .sets
        .iter()
        .map(|s| {
            let mut keys: Vec<&String> = s.pictures.keys().collect();
            keys.sort_by_key(|k| rank(k));
            Set {
                name: s.name.clone(),
                config: true,
                pictures: keys
                    .into_iter()
                    .map(|k| SetPicture {
                        monitor: k.clone(),
                        path: cfg.abs(&s.pictures[k]).to_string_lossy().into_owned(),
                    })
                    .collect(),
                seed: s.seed.clone(),
            }
        })
        .collect();
    for s in &picks.sets {
        if out.iter().any(|o| o.name == s.name) {
            continue;
        }
        out.push(Set {
            name: s.name.clone(),
            config: false,
            pictures: s
                .pictures
                .iter()
                .map(|p| SetPicture {
                    monitor: p.monitor.clone(),
                    path: p.path.clone(),
                })
                .collect(),
            seed: s.seed.clone(),
        });
    }
    out.sort_by_key(|s| s.name.to_lowercase());
    out
}

/// A saved and a declared set of one name: the saved one is set aside.
pub fn shadowed(cfg: &Config, picks: &Picks) -> Vec<String> {
    picks
        .sets
        .iter()
        .filter(|s| cfg.sets.iter().any(|c| c.name == s.name))
        .map(|s| s.name.clone())
        .collect()
}

/// Is `path` inside one of the private folders (relative to `dir`)?
pub fn is_private(path: &str, dir: &Path, private: &[String]) -> bool {
    Path::new(path)
        .strip_prefix(dir)
        .is_ok_and(|rel| private.iter().any(|f| rel.starts_with(f)))
}

/// The sets as the picker shows them, placed on the monitors connected now.
pub fn wire(
    sets: &[Set],
    monitors: &[Monitor],
    roles: &Roles,
    dir: &Path,
    private: &[String],
) -> Vec<WallpaperSet> {
    sets.iter()
        .map(|s| WallpaperSet {
            name: s.name.clone(),
            config: s.config,
            pictures: s.pictures.clone(),
            seed: s.seed.clone(),
            placed: place::place(&s.pictures, monitors, roles),
            private: s.pictures.iter().any(|p| is_private(&p.path, dir, private)),
        })
        .collect()
}

/// The hook for 127's `wallpaper.set_group { name }`: applies the set named
/// `name` as if picked in the picker. An unknown name is logged and shown as
/// a notice (a rule may name a saved set that isn't there yet).
pub fn apply_set(bus: &Bus, name: &str) {
    bus.publish(Event::Client(ClientMsg::WallpaperSets {
        op: SetOp::Apply,
        name: Some(name.into()),
        seed: None,
    }));
}

#[cfg(test)]
mod tests {
    use super::*;

    fn cfg(t: &str) -> Config {
        toml::from_str(t).unwrap()
    }

    #[test]
    fn declared_sets_sorted_left_to_right_and_win() {
        let c = cfg(r#"
dir = "/w"
[[sets]]
name = "Forest"
seed = "all"
pictures = { right-of-main = "c.jpg", main = "/abs/b.jpg", left-of-main = "a.jpg", "desc:Dell" = "d.jpg" }
"#);
        c.validate().unwrap();
        let picks = Picks {
            sets: vec![
                SavedSet {
                    name: "Forest".into(),
                    pictures: vec![],
                    seed: None,
                },
                SavedSet {
                    name: "alpine".into(),
                    pictures: vec![SavedPicture {
                        monitor: "main".into(),
                        path: "/p/x.jpg".into(),
                    }],
                    seed: None,
                },
            ],
            ..Picks::default()
        };
        let all = all(&c, &picks);
        assert_eq!(
            all.iter().map(|s| s.name.as_str()).collect::<Vec<_>>(),
            ["alpine", "Forest"]
        );
        let f = &all[1];
        assert!(f.config);
        assert_eq!(f.seed.as_deref(), Some("all"));
        let got: Vec<(&str, &str)> = f
            .pictures
            .iter()
            .map(|p| (p.monitor.as_str(), p.path.as_str()))
            .collect();
        assert_eq!(
            got,
            [
                ("left-of-main", "/w/a.jpg"),
                ("main", "/abs/b.jpg"),
                ("right-of-main", "/w/c.jpg"),
                ("desc:Dell", "/w/d.jpg"),
            ]
        );
        assert_eq!(shadowed(&c, &picks), ["Forest"]);
    }

    #[test]
    fn validate_sets() {
        for (t, want) in [
            (
                "[[sets]]\nname = \"\"\npictures = { main = \"a\" }",
                "name is empty",
            ),
            ("[[sets]]\nname = \"a\"\npictures = {}", "no pictures"),
            (
                "[[sets]]\nname = \"a\"\npictures = { main = \"a\" }\n[[sets]]\nname = \"a\"\npictures = { main = \"b\" }",
                "used twice",
            ),
            (
                "[[sets]]\nname = \"a\"\nseed = \" \"\npictures = { main = \"a\" }",
                "seed is empty",
            ),
        ] {
            let err = cfg(t).validate().unwrap_err().to_string();
            assert!(err.contains(want), "{t}: {err}");
        }
    }

    #[test]
    fn private_paths() {
        let dir = Path::new("/w");
        let p = ["nsfw".to_string()];
        assert!(is_private("/w/nsfw/a.jpg", dir, &p));
        assert!(!is_private("/w/nsfwx/a.jpg", dir, &p));
        assert!(!is_private("/elsewhere/nsfw/a.jpg", dir, &p));
    }
}

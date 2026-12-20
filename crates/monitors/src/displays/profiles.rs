//! Profiles (kanshi-like): a kept layout per set of connected monitors,
//! keyed by the monitors' identities, so a port change doesn't matter.
//! Persisted through the `LayoutStore` port with the workspaces' homes.

use std::collections::BTreeMap;
use std::path::PathBuf;

use serde::{Deserialize, Serialize};
use spectra_core::model::{
    Monitor, Output, OutputSetting, ProfileSummary, VideoMode, Vrr, is_panel, stable_selector,
};

use super::rescue::Away;

/// An output as the selector logic sees it.
fn monitor(o: &Output) -> Monitor {
    Monitor {
        name: o.name().to_string(),
        description: o.description.clone(),
        make: o.make.clone(),
        model: o.model.clone(),
        serial: o.serial.clone(),
        ..Monitor::default()
    }
}

/// An output's identity among `all`: its serial, else its description,
/// else its connector.
pub fn identity(o: &Output, all: &[Output]) -> String {
    let ms: Vec<Monitor> = all.iter().map(monitor).collect();
    stable_selector(&monitor(o), &ms)
}

/// The set's key: its outputs' identities, sorted.
pub fn set_key(all: &[Output]) -> String {
    let mut v: Vec<String> = all.iter().map(|o| identity(o, all)).collect();
    v.sort();
    v.join(" + ")
}

/// The set's name: the external monitors' models, left to right, else
/// "Built-in".
pub fn set_name(all: &[Output]) -> String {
    let mut ext: Vec<&Output> = all.iter().filter(|o| !is_panel(o.name())).collect();
    ext.sort_by_key(|o| o.now.x);
    if ext.is_empty() {
        return "Built-in".into();
    }
    ext.iter()
        .map(|o| {
            if o.model.is_empty() {
                o.name().to_string()
            } else {
                o.model.clone()
            }
        })
        .collect::<Vec<_>>()
        .join(" + ")
}

/// One output of a profile, by identity.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
pub struct Saved {
    pub key: String,
    pub enabled: bool,
    pub mode: VideoMode,
    pub x: i32,
    pub y: i32,
    pub scale: f64,
    pub transform: u8,
    /// The identity of the output it shows.
    pub mirror: Option<String>,
    pub vrr: Vrr,
    pub ten_bit: bool,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq, Default)]
#[serde(default)]
pub struct Profile {
    pub name: String,
    pub outputs: Vec<Saved>,
    /// The main monitor picked on the page (an identity); overrides
    /// `[monitors] main` for this set.
    pub main: Option<String>,
}

/// `displays.json`: set key -> profile, workspace -> home identity, and
/// the windows away from their monitor.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq, Default)]
#[serde(default)]
pub struct Store {
    pub profiles: BTreeMap<String, Profile>,
    pub homes: BTreeMap<i64, String>,
    pub away: BTreeMap<String, Away>,
}

/// The persistence port.
pub trait LayoutStore: Send {
    fn load(&self) -> Store;
    fn save(&self, store: &Store);
}

/// The JSON file adapter.
pub struct FileStore(pub PathBuf);

impl LayoutStore for FileStore {
    fn load(&self) -> Store {
        spectra_core::choices::load(&self.0, "displays")
    }
    fn save(&self, store: &Store) {
        spectra_core::choices::save(&self.0, store, "displays");
    }
}

/// The profile of a layout on `all`.
pub fn profile(all: &[Output], settings: &[OutputSetting], main: Option<String>) -> Profile {
    let key_of = |conn: &str| {
        all.iter()
            .find(|o| o.name() == conn)
            .map(|o| identity(o, all))
    };
    Profile {
        name: set_name(all),
        outputs: settings
            .iter()
            .filter_map(|s| {
                Some(Saved {
                    key: key_of(&s.output)?,
                    enabled: s.enabled,
                    mode: s.mode.clone(),
                    x: s.x,
                    y: s.y,
                    scale: s.scale,
                    transform: s.transform,
                    mirror: s.mirror.as_deref().and_then(key_of),
                    vrr: s.vrr,
                    ten_bit: s.ten_bit,
                })
            })
            .collect(),
        main,
    }
}

/// A profile as settings for the outputs connected now (by connector);
/// `None` when one of its outputs is missing.
pub fn settings(p: &Profile, all: &[Output]) -> Option<Vec<OutputSetting>> {
    let conn = |key: &str| {
        all.iter()
            .find(|o| identity(o, all) == key)
            .map(|o| o.name().to_string())
    };
    p.outputs
        .iter()
        .map(|s| {
            Some(OutputSetting {
                output: conn(&s.key)?,
                enabled: s.enabled,
                mode: s.mode.clone(),
                x: s.x,
                y: s.y,
                scale: s.scale,
                transform: s.transform,
                mirror: match &s.mirror {
                    Some(k) => Some(conn(k)?),
                    None => None,
                },
                vrr: s.vrr,
                ten_bit: s.ten_bit,
            })
        })
        .collect()
}

/// Whether the outputs run something else than `want` (rounding aside).
pub fn differs(all: &[Output], want: &[OutputSetting]) -> bool {
    want.iter().any(|w| {
        let Some(o) = all.iter().find(|o| o.name() == w.output) else {
            return true;
        };
        let n = &o.now;
        if !w.enabled || !n.enabled {
            return w.enabled != n.enabled;
        }
        n.mode.width != w.mode.width
            || n.mode.height != w.mode.height
            || (n.mode.refresh - w.mode.refresh).abs() > 0.5
            || n.x != w.x
            || n.y != w.y
            || (n.scale - w.scale).abs() > 0.01
            || n.transform != w.transform
            || n.mirror != w.mirror
    })
}

pub fn summaries(store: &Store, current: Option<&str>) -> Vec<ProfileSummary> {
    store
        .profiles
        .iter()
        .map(|(k, p)| ProfileSummary {
            name: p.name.clone(),
            key: k.clone(),
            current: current == Some(k.as_str()),
        })
        .collect()
}

/// Forgets a profile by name or key, or all; whether any went.
pub fn forget(store: &mut Store, which: &str) -> bool {
    let before = store.profiles.len();
    if which == "all" {
        store.profiles.clear();
    } else {
        store
            .profiles
            .retain(|k, p| k != which && !p.name.eq_ignore_ascii_case(which));
    }
    store.profiles.len() != before
}

#[cfg(test)]
#[path = "profiles_tests.rs"]
mod tests;

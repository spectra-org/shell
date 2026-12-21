//! Tier 2, QML plugins: the daemon finds and checks them (`plugin.toml`,
//! the api, the import lint), hands the shell what to load
//! (`state.plugins.qml`), turns the shell's load reports into health and
//! runs their commands (`host`).

pub mod calls;
pub mod copies;
pub mod discover;
pub mod host;
pub mod lint;
pub mod manifest;

use std::collections::HashSet;
use std::path::{Component, Path};

use spectra_core::model::{Health, PluginKind, PluginStatus, QmlPlugin};

use crate::config::PluginEntry;
use crate::health::backoff::Backoff;
use crate::log::PluginLog;
use manifest::{Kind, Manifest, Problem};

/// A `[plugins.<name>]` entry as the registry and the host take it.
pub struct Registered {
    pub status: PluginStatus,
    /// Its log (every kind has one).
    pub log: PluginLog,
    /// A QML plugin that is enabled, placed and passed every check.
    pub qml: Option<QmlPlugin>,
}

/// The entry file of a slot: a `.qml` file inside the folder.
fn slot_file(dir: &Path, slot: &str, file: &str) -> Result<String, Problem> {
    let rel = Path::new(file);
    let inside = rel
        .components()
        .all(|c| matches!(c, Component::Normal(_) | Component::CurDir));
    if !inside || rel.extension().is_none_or(|x| x != "qml") {
        return Err(Problem::stopped(format!(
            "slots.{slot}: {file:?} must be a .qml file in the folder"
        )));
    }
    let p = dir.join(rel);
    if !p.is_file() {
        return Err(Problem::stopped(format!("slots.{slot}: no file {file}")));
    }
    Ok(p.display().to_string())
}

/// Checks a QML plugin's folder: its slot files and, unless
/// `unsafe_imports`, the lint. `rev`: the shell reloads on a change.
pub fn check(m: &Manifest, dir: &Path, e: &PluginEntry, rev: u32) -> Result<QmlPlugin, Problem> {
    let mut slots = std::collections::BTreeMap::new();
    for (slot, file) in &m.slots {
        slots.insert(slot.clone(), slot_file(dir, slot, file)?);
    }
    if !e.unsafe_imports {
        let found = lint::check(dir);
        if !found.is_empty() {
            return Err(Problem::stopped(lint::reason(&found)));
        }
    }
    Ok(QmlPlugin {
        dir: dir.display().to_string(),
        version: m.version.clone(),
        api: m.api.clone(),
        slots,
        settings: serde_json::to_value(&e.settings).unwrap_or_default(),
        widget: e.widget.clone(),
        rev,
    })
}

/// Placed: a `plugin:<name>` bar entry (its bar slot), or a widget slot
/// with `[plugins.<name>.widget]`.
fn placed(name: &str, m: &Manifest, e: &PluginEntry, entries: &HashSet<String>) -> bool {
    (entries.contains(&format!("plugin:{name}")) && m.slots.contains_key("bar"))
        || (m.slots.contains_key("widget") && e.widget.is_some())
}

/// Reads and checks one `[plugins.<name>]` entry (its `src` already
/// resolved, `discover`).
pub fn register(
    name: &str,
    e: &PluginEntry,
    entries: &HashSet<String>,
    log_dir: &Path,
) -> Registered {
    let src = e.src.clone().unwrap_or_default();
    let log = PluginLog::open(log_dir, name);
    let mut status = PluginStatus {
        name: name.to_string(),
        kind: PluginKind::Qml,
        source: src.clone(),
        placed: entries.contains(&format!("plugin:{name}")),
        max_tries: Backoff::max_tries(),
        log: log.path().display().to_string(),
        ..Default::default()
    };
    let fail = |mut status: PluginStatus, p: Problem, log: PluginLog| {
        log.line(&format!("not loaded: {}", p.reason));
        status.health = p.health;
        status.reason = p.reason;
        Registered {
            status,
            log,
            qml: None,
        }
    };
    let dir = Path::new(&src);
    let m = match Manifest::read(dir, name) {
        Ok(m) => m,
        Err(p) => return fail(status, p, log),
    };
    status.api = Some(m.api.clone());
    status.detail = format!("v{}", m.version);
    status.slots = m.slots.keys().cloned().collect();
    if m.kind == Kind::Process {
        status.kind = PluginKind::Process;
        // Tier 3 takes these first (`process::register`): not reached in the loop.
        status.reason = "a process plugin: started by tier 3".into();
        return Registered {
            status,
            log,
            qml: None,
        };
    }
    status.placed = placed(name, &m, e, entries);
    if entries.contains(&format!("plugin:{name}")) && !m.slots.contains_key("bar") {
        status.reason = "placed in the bar, but it has no bar slot".into();
    }
    if !e.enable {
        status.reason = "enable = false".into();
        return Registered {
            status,
            log,
            qml: None,
        };
    }
    let qml = match check(&m, dir, e, 0) {
        Ok(q) => q,
        Err(p) => return fail(status, p, log),
    };
    if !status.placed {
        return Registered {
            status,
            log,
            qml: None,
        };
    }
    status.health = Health::Starting;
    log.line(&format!("loading v{} (api {})", m.version, m.api));
    Registered {
        status,
        log,
        qml: Some(qml),
    }
}

#[cfg(test)]
mod tests;

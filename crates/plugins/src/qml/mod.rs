//! A plugin's look, its QML files: the daemon checks them (the slot files,
//! the import lint), hands the shell what to load (`state.plugins.qml`),
//! turns the shell's load reports into health and runs their commands
//! (`host`).

pub mod calls;
pub mod copies;
pub mod discover;
pub mod host;
pub mod lint;

use std::path::{Component, Path};

use spectra_core::model::{PluginWindow, QmlPlugin};

use crate::config::PluginEntry;
use crate::manifest::{Manifest, Problem};

/// The entry file of a slot: a `.qml` file inside the folder.
fn slot_file(dir: &Path, slot: &str, file: &str) -> Result<String, Problem> {
    let rel = Path::new(file);
    let inside = rel
        .components()
        .all(|c| matches!(c, Component::Normal(_) | Component::CurDir));
    if !inside || rel.extension().is_none_or(|x| x != "qml") {
        return Err(Problem::stopped(format!(
            "look.{slot}: {file:?} must be a .qml file in the folder"
        )));
    }
    let p = dir.join(rel);
    if !p.is_file() {
        return Err(Problem::stopped(format!("look.{slot}: no file {file}")));
    }
    Ok(p.display().to_string())
}

/// Checks a look's folder: its slot files and, unless
/// `unsafe_imports`, the lint. `rev`: the shell reloads on a change.
pub fn check(m: &Manifest, dir: &Path, e: &PluginEntry, rev: u32) -> Result<QmlPlugin, Problem> {
    let mut slots = std::collections::BTreeMap::new();
    for (slot, file) in &m.look {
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
        window: m.look.contains_key("window").then(|| {
            let prefs = e.window.clone().unwrap_or_default();
            PluginWindow {
                title: if m.window.title.is_empty() {
                    m.name.clone()
                } else {
                    m.window.title.clone()
                },
                icon: if m.window.icon.is_empty() {
                    "extension".into()
                } else {
                    m.window.icon.clone()
                },
                size: prefs.size.or(m.window.size),
                mode: prefs.mode,
            }
        }),
    })
}

#[cfg(test)]
mod tests;

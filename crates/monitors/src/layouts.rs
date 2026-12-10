//! Dock and undock layouts (166 DK2): which workspace was on which
//! monitor, remembered per set of connected monitors (keyed by stable
//! specs: serial, else description, else connector). When a known set
//! comes back while the daemon runs, the workspaces go back where they
//! were. Never on the first snapshot: a set that never changes (a
//! desktop) is never restored. Pure: the loop in lib.rs feeds snapshots
//! and carries out the moves.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};
use spectra_core::model::{
    LayoutSummary, LayoutsInfo, Monitor, Snapshot, WorkspaceMove, is_panel, stable_selector,
};

/// One set's layout: workspace id → the stable spec of its monitor.
#[derive(Serialize, Deserialize, Default, Debug, Clone, PartialEq)]
#[serde(default)]
pub struct Layout {
    pub name: String,
    pub workspaces: BTreeMap<i64, String>,
}

/// `layouts.json`: set key → layout.
#[derive(Serialize, Deserialize, Default, Debug, Clone, PartialEq)]
#[serde(default)]
pub struct Store {
    pub layouts: BTreeMap<String, Layout>,
}

/// Hyprland's stand-ins when no screen is left are no monitors.
fn real(ms: &[Monitor]) -> Vec<Monitor> {
    ms.iter()
        .filter(|m| !m.name.starts_with("FALLBACK") && !m.name.starts_with("HEADLESS"))
        .cloned()
        .collect()
}

/// The set's key: its monitors' stable specs, sorted.
pub fn key(ms: &[Monitor]) -> String {
    let mut v: Vec<String> = ms.iter().map(|m| stable_selector(m, ms)).collect();
    v.sort();
    v.join(" + ")
}

/// The set's name: the external monitors' models (left to right), else
/// "Built-in" for the panel alone.
pub fn name(ms: &[Monitor]) -> String {
    let mut ext: Vec<&Monitor> = ms.iter().filter(|m| !is_panel(&m.name)).collect();
    ext.sort_by_key(|m| m.x);
    if ext.is_empty() {
        return "Built-in".into();
    }
    ext.iter()
        .map(|m| {
            if m.model.is_empty() {
                m.name.clone()
            } else {
                m.model.clone()
            }
        })
        .collect::<Vec<_>>()
        .join(" + ")
}

/// Where each workspace is now (id → connector): the monitors' active
/// workspaces and every window's. Special workspaces (ids below 1) stay out.
fn located(snap: &Snapshot) -> BTreeMap<i64, String> {
    let mut at = BTreeMap::new();
    for m in &snap.monitors {
        if m.active_ws > 0 {
            at.insert(m.active_ws, m.name.clone());
        }
    }
    for w in &snap.windows {
        if w.workspace > 0 && !w.monitor.is_empty() {
            at.insert(w.workspace, w.monitor.clone());
        }
    }
    at
}

/// What a snapshot asks for.
#[derive(Debug, Default, PartialEq)]
pub struct Step {
    pub moves: Vec<WorkspaceMove>,
    /// The set changed or the placement did: `layouts.json` is out of date.
    pub dirty: bool,
    /// Another set of monitors than the last snapshot's.
    pub changed: bool,
}

#[derive(Debug, Default)]
pub struct Tracker {
    pub store: Store,
    current: Option<String>,
    restored: Option<String>,
    seq: u64,
}

impl Tracker {
    pub fn new(store: Store) -> Tracker {
        Tracker {
            store,
            ..Tracker::default()
        }
    }

    /// One snapshot: a new set that is known (and not the first one seen)
    /// is restored; otherwise the placement is remembered under the set.
    pub fn observe(&mut self, snap: &Snapshot) -> Step {
        let ms = real(&snap.monitors);
        if ms.is_empty() {
            return Step::default();
        }
        let k = key(&ms);
        let first = self.current.is_none();
        let changed = self.current.as_deref() != Some(k.as_str());
        self.current = Some(k.clone());
        if changed && !first && ms.len() > 1 {
            let moves = self.plan(&k, &ms, snap);
            if !moves.is_empty() {
                self.restored = Some(self.store.layouts[&k].name.clone());
                self.seq += 1;
                return Step {
                    moves,
                    dirty: true,
                    changed,
                };
            }
        }
        let layout = Layout {
            name: name(&ms),
            workspaces: located(snap)
                .into_iter()
                .filter_map(|(ws, conn)| {
                    let m = ms.iter().find(|m| m.name == conn)?;
                    Some((ws, stable_selector(m, &ms)))
                })
                .collect(),
        };
        let dirty = changed || self.store.layouts.get(&k) != Some(&layout);
        self.store.layouts.insert(k, layout);
        Step {
            moves: Vec::new(),
            dirty,
            changed,
        }
    }

    /// The moves that put the set's workspaces back: only workspaces that
    /// exist now and sit on another monitor than remembered.
    fn plan(&self, k: &str, ms: &[Monitor], snap: &Snapshot) -> Vec<WorkspaceMove> {
        let Some(layout) = self.store.layouts.get(k) else {
            return Vec::new();
        };
        let now = located(snap);
        layout
            .workspaces
            .iter()
            .filter_map(|(ws, spec)| {
                let to = ms.iter().find(|m| m.matches(spec))?;
                (now.get(ws)? != &to.name).then(|| WorkspaceMove {
                    workspace: *ws,
                    monitor: to.name.clone(),
                })
            })
            .collect()
    }

    /// Forgets a layout by name or key, or all with `"all"`; whether any went.
    pub fn forget(&mut self, which: &str) -> bool {
        let before = self.store.layouts.len();
        if which == "all" {
            self.store.layouts.clear();
        } else {
            self.store
                .layouts
                .retain(|k, l| k != which && !l.name.eq_ignore_ascii_case(which));
        }
        self.store.layouts.len() != before
    }

    pub fn info(&self, enable: bool) -> LayoutsInfo {
        LayoutsInfo {
            enable,
            saved: self
                .store
                .layouts
                .iter()
                .map(|(k, l)| LayoutSummary {
                    name: l.name.clone(),
                    key: k.clone(),
                    workspaces: l.workspaces.len(),
                    current: self.current.as_deref() == Some(k.as_str()),
                })
                .collect(),
            restored: self.restored.clone(),
            restored_seq: self.seq,
        }
    }
}

mod keep;
pub use keep::Keep;

#[cfg(test)]
mod tests;

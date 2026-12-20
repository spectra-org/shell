//! Windows come back: each workspace remembers its home monitor (by
//! identity). When the set of monitors changes, a workspace whose home is
//! connected goes back there; one whose home is gone goes to the main
//! monitor (else any) unless it is there already. Hyprland moves them off
//! an unplugged monitor by itself and back only to the same connector, so
//! this covers port changes, the main monitor as the target and homes
//! across a fallback output. Pure: the service feeds snapshots and carries
//! out the moves.

use std::collections::{BTreeMap, BTreeSet};

use spectra_core::model::{Monitor, Snapshot, WorkspaceMove, stable_selector};

/// Hyprland's stand-ins when no real monitor is left.
pub fn stand_in(name: &str) -> bool {
    name.starts_with("FALLBACK") || name.starts_with("HEADLESS")
}

/// Where each workspace is now (id -> connector): the monitors' active
/// workspaces and every window's. Special workspaces stay out.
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

/// A workspace this moved, until it is seen there (then until you move it).
#[derive(Debug, Clone)]
struct Moved {
    to: String,
    seen: bool,
}

#[derive(Debug, Default)]
pub struct Rescue {
    /// Workspace -> its home monitor's identity.
    pub homes: BTreeMap<i64, String>,
    moved: BTreeMap<i64, Moved>,
    set: Option<BTreeSet<String>>,
}

/// What one snapshot asks for.
#[derive(Debug, Default, PartialEq)]
pub struct Step {
    pub moves: Vec<WorkspaceMove>,
    /// The homes changed (persist them).
    pub dirty: bool,
}

impl Rescue {
    pub fn new(homes: BTreeMap<i64, String>) -> Rescue {
        Rescue {
            homes,
            ..Rescue::default()
        }
    }

    /// One snapshot; `main` is the main monitor's connector. `hold`: plan
    /// nothing this time (the dock layouts restore this set).
    pub fn observe(&mut self, snap: &Snapshot, main: Option<&str>, hold: bool) -> Step {
        let real: Vec<&Monitor> = snap
            .monitors
            .iter()
            .filter(|m| !stand_in(&m.name))
            .collect();
        let all: Vec<Monitor> = real.iter().map(|m| (*m).clone()).collect();
        let key_of = |name: &str| {
            real.iter()
                .find(|m| m.name == name)
                .map(|m| stable_selector(m, &all))
        };
        let set: BTreeSet<String> = real.iter().map(|m| stable_selector(m, &all)).collect();
        let first = self.set.is_none();
        let changed = self.set.as_ref() != Some(&set);
        self.set = Some(set);
        let at = located(snap);
        if real.is_empty() {
            return Step::default();
        }
        if changed && !hold {
            let target = main
                .filter(|m| real.iter().any(|r| r.name == *m))
                .unwrap_or(&real[0].name)
                .to_string();
            let mut moves = Vec::new();
            for (ws, conn) in &at {
                let known = self.homes.contains_key(ws);
                let home = self.homes.get(ws).and_then(|k| {
                    real.iter()
                        .find(|m| stable_selector(m, &all) == *k || m.matches(k))
                        .map(|m| m.name.clone())
                });
                let away = known && home.is_none();
                let to = match home {
                    Some(h) if !first => h,
                    // At the first look where it is wins (no moves at login).
                    Some(_) => conn.clone(),
                    // Home gone (or never known): off a stand-in always; to
                    // the main monitor on a change, not at the first look.
                    None if stand_in(conn) => target.clone(),
                    None if away && !first => target.clone(),
                    None => conn.clone(),
                };
                if away || to != *conn {
                    // Away from home: its home stays until you move it.
                    self.moved.insert(
                        *ws,
                        Moved {
                            to: to.clone(),
                            seen: to == *conn,
                        },
                    );
                }
                if to != *conn {
                    moves.push(WorkspaceMove {
                        workspace: *ws,
                        monitor: to,
                    });
                }
            }
            if !moves.is_empty() {
                return Step {
                    moves,
                    dirty: false,
                };
            }
        }
        // The set holds: where a workspace is is its home, unless this put
        // it there (or is about to).
        let mut dirty = false;
        for (ws, conn) in &at {
            let Some(key) = key_of(conn) else { continue };
            if let Some(m) = self.moved.get_mut(ws) {
                if m.to == *conn {
                    m.seen = true;
                    continue;
                }
                if !m.seen {
                    continue;
                }
                self.moved.remove(ws);
            }
            if self.homes.get(ws) != Some(&key) {
                self.homes.insert(*ws, key);
                dirty = true;
            }
        }
        Step {
            moves: Vec::new(),
            dirty,
        }
    }
}

#[cfg(test)]
#[path = "rescue_tests.rs"]
mod tests;

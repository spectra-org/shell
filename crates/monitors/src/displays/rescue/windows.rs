//! The `windows` strategy, for a range of workspaces per monitor
//! (hyprsplit: monitor k owns k*n+1..k*n+n). A gone monitor's workspaces
//! land on another monitor outside its range, where Super+N never reaches
//! them; so each window on a workspace no connected monitor owns goes to the
//! same slot of the main monitor's range (12 becomes 2) and remembers its
//! home (the gone monitor's identity and the slot). When that monitor is
//! back (any port), the window returns to its slot there, unless you moved
//! it meanwhile. Windows by address only, never by title (009).

use std::collections::{BTreeMap, BTreeSet};

use serde::{Deserialize, Serialize};
use spectra_core::displays::WorkspaceScheme;
use spectra_core::model::{Monitor, WindowMove, stable_selector};

use super::{Now, Step, Strategy, stand_in};

/// A window this moved off its monitor.
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
pub struct Away {
    /// Its monitor's identity.
    pub home: String,
    /// Its place in that monitor's range, from 1.
    pub slot: i64,
    /// The workspace it was put on.
    pub put: i64,
    /// Seen there (until then a different workspace is the move pending,
    /// after it is you moving it).
    #[serde(default)]
    pub seen: bool,
}

#[derive(Debug, Default)]
pub struct WindowRescue {
    /// Window address -> where it belongs.
    pub away: BTreeMap<String, Away>,
    /// A range's first workspace -> the identity of the monitor that had it.
    owners: BTreeMap<i64, String>,
    set: Option<BTreeSet<String>>,
}

/// The first workspace of the range `ws` is in, and its slot.
fn slot_of(ws: i64, size: i64) -> (i64, i64) {
    let first = (ws - 1).div_euclid(size) * size + 1;
    (first, ws - first + 1)
}

impl WindowRescue {
    pub fn new(away: BTreeMap<String, Away>) -> WindowRescue {
        WindowRescue {
            away,
            ..WindowRescue::default()
        }
    }

    fn plan(
        &mut self,
        now: &Now<'_>,
        real: &[&Monitor],
        ident: &dyn Fn(&Monitor) -> String,
        ranges: &BTreeMap<String, (i64, i64)>,
    ) -> Step {
        let mut step = Step::default();
        let range = |name: &str| ranges.get(name).copied();
        let owned = |ws: i64| {
            real.iter()
                .any(|m| range(&m.name).is_some_and(|(a, b)| (a..=b).contains(&ws)))
        };
        let wins = || {
            now.snap
                .windows
                .iter()
                .filter(|w| w.workspace > 0 && !w.address.is_empty() && !w.hidden)
        };
        // Back home: windows still where this put them.
        let mut returned = BTreeSet::new();
        let away = std::mem::take(&mut self.away);
        for (addr, a) in away {
            let Some(w) = wins().find(|w| w.address == addr) else {
                step.dirty = true;
                continue;
            };
            let ours = w.workspace == a.put || !a.seen;
            let home = real
                .iter()
                .find(|m| ident(m) == a.home || m.matches(&a.home))
                .and_then(|m| Some((m, range(&m.name)?)));
            match (ours, home) {
                (false, _) => step.dirty = true,
                (true, Some((m, (first, _)))) => {
                    step.windows.push(WindowMove {
                        address: addr.clone(),
                        workspace: first + a.slot - 1,
                        monitor: m.name.clone(),
                    });
                    returned.insert(addr);
                    step.dirty = true;
                }
                (true, None) => {
                    self.away.insert(addr, a);
                }
            }
        }
        // Off a range no monitor owns: the same slot on the main monitor.
        let target = now
            .main
            .and_then(|n| real.iter().find(|m| m.name == n && range(n).is_some()))
            .or_else(|| real.iter().find(|m| range(&m.name).is_some()));
        let Some(target) = target else { return step };
        let (tfirst, tlast) = range(&target.name).unwrap_or_default();
        let size = tlast - tfirst + 1;
        for w in wins() {
            if returned.contains(&w.address) || owned(w.workspace) || size < 1 {
                continue;
            }
            let (first, slot) = slot_of(w.workspace, size);
            let put = tfirst + slot - 1;
            step.windows.push(WindowMove {
                address: w.address.clone(),
                workspace: put,
                monitor: target.name.clone(),
            });
            let home = self
                .away
                .get(&w.address)
                .map(|a| a.home.clone())
                .or_else(|| self.owners.get(&first).cloned());
            if let Some(home) = home {
                self.away.insert(
                    w.address.clone(),
                    Away {
                        home,
                        slot,
                        put,
                        seen: false,
                    },
                );
                step.dirty = true;
            }
        }
        step
    }

    /// The set holds: notes where the moved windows are seen, and drops
    /// the ones you moved or closed.
    fn follow(&mut self, now: &Now<'_>) -> bool {
        let mut dirty = false;
        self.away.retain(|addr, a| {
            match now.snap.windows.iter().find(|w| w.address == *addr) {
                Some(w) if w.workspace == a.put => {
                    dirty |= !a.seen;
                    a.seen = true;
                    true
                }
                // Not there yet: the move is pending.
                _ if !a.seen => true,
                _ => {
                    dirty = true;
                    false
                }
            }
        });
        dirty
    }
}

impl Strategy for WindowRescue {
    fn observe(&mut self, now: &Now<'_>) -> Step {
        let WorkspaceScheme::PerOutput(ranges) = now.scheme else {
            return Step::default();
        };
        let real: Vec<&Monitor> = now
            .snap
            .monitors
            .iter()
            .filter(|m| !stand_in(&m.name))
            .collect();
        let all: Vec<Monitor> = real.iter().map(|m| (*m).clone()).collect();
        let ident = |m: &Monitor| stable_selector(m, &all);
        let set: BTreeSet<String> = real.iter().map(|m| ident(m)).collect();
        let changed = self.set.as_ref() != Some(&set);
        self.set = Some(set);
        if real.is_empty() {
            return Step::default();
        }
        let step = if changed && !now.hold {
            self.plan(now, &real, &ident, ranges)
        } else {
            Step {
                dirty: self.follow(now),
                ..Step::default()
            }
        };
        for m in &real {
            if let Some((first, _)) = ranges.get(&m.name) {
                self.owners.insert(*first, ident(m));
            }
        }
        step
    }
}

#[cfg(test)]
#[path = "windows_tests.rs"]
mod tests;

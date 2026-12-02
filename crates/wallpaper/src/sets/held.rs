//! `wallpaper.group` (128, 136): a mode holds a set, e.g. a schedule's
//! slot. Applied when the held name changes, as a pick of that set, so a
//! picture picked by hand stays until the next change; when no mode holds
//! one any more, the picks from before the first held set come back.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};
use spectra_core::bus::Bus;

use crate::{Picks, State};

/// The picks before a mode first held a set (kept in the picks file, so a
/// restart in between still finds them).
#[derive(Serialize, Deserialize, Debug, Clone, Default, PartialEq, Eq, schemars::JsonSchema)]
#[serde(default)]
pub struct HeldBefore {
    pub monitors: BTreeMap<String, String>,
    pub default: Option<String>,
    pub set: Option<String>,
    pub set_applied: BTreeMap<String, String>,
}

impl HeldBefore {
    fn of(p: &Picks) -> HeldBefore {
        HeldBefore {
            monitors: p.monitors.clone(),
            default: p.default.clone(),
            set: p.set.clone(),
            set_applied: p.set_applied.clone(),
        }
    }

    fn restore(self, p: &mut Picks) {
        p.monitors = self.monitors;
        p.default = self.default;
        p.set = self.set;
        p.set_applied = self.set_applied;
    }
}

impl State {
    /// The set the modes hold now (`None`: none).
    pub(crate) fn on_group(&mut self, group: Option<String>, bus: &Bus) {
        let first = !self.group_seen;
        self.group_seen = true;
        if group == self.group && !(first && group.is_none()) {
            return;
        }
        self.group = group.clone();
        match group {
            Some(name) => {
                if self.picks.held_before.is_none() {
                    self.picks.held_before = Some(HeldBefore::of(&self.picks));
                    self.save();
                }
                // A restart while held: what shows (changed by hand or not)
                // stays until the next change.
                if first && self.picks.set.as_deref() == Some(&name) {
                    return;
                }
                eprintln!("wallpaper: set {name:?} held by a mode");
                self.apply_set(&name, bus);
            }
            None => {
                let Some(before) = self.picks.held_before.take() else {
                    return;
                };
                eprintln!("wallpaper: no set held any more; the picks from before");
                before.restore(&mut self.picks);
                self.save();
                self.restart_timer();
                self.update_list(self.list.clone(), bus);
            }
        }
    }
}

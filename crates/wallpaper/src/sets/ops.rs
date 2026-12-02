//! What the daemon does with sets: apply, save, delete, step, and follow
//! the monitors while the set applied last is unchanged.

use std::collections::BTreeMap;
use std::path::Path;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::ActiveSet;
use spectra_core::protocol::SetOp;

use super::place::{key_for, place};
use super::{SavedPicture, SavedSet, Set, all};
use crate::State;

impl State {
    pub(crate) fn sets(&self) -> Vec<Set> {
        all(&self.cfg, &self.picks)
    }

    /// The picture picked for monitor `name` (not a mode's or the sharing
    /// one): its own pick, else the default pick, else `default`.
    pub(crate) fn picked(&self, name: &str) -> Option<String> {
        self.picks
            .monitors
            .get(name)
            .or(self.picks.default.as_ref())
            .cloned()
            .or_else(|| {
                self.cfg
                    .default
                    .as_deref()
                    .map(|d| self.cfg.abs(d).to_string_lossy().into_owned())
            })
    }

    /// The connected monitors whose pick differs from what the set applied
    /// last put there.
    pub(crate) fn set_changed(&self) -> Vec<String> {
        self.monitors
            .iter()
            .filter_map(|m| {
                let want = self.picks.set_applied.get(&m.name)?;
                (self.picked(&m.name).as_ref() != Some(want)).then(|| m.name.clone())
            })
            .collect()
    }

    pub(crate) fn active_set(&self) -> Option<ActiveSet> {
        let name = self.picks.set.clone()?;
        self.sets()
            .iter()
            .any(|s| s.name == name)
            .then(|| ActiveSet {
                name,
                changed: self.set_changed(),
            })
    }

    pub(crate) fn on_sets(
        &mut self,
        op: SetOp,
        name: Option<String>,
        seed: Option<String>,
        bus: &Bus,
    ) {
        let need = |what: &str| {
            if name.is_none() {
                eprintln!("wallpaper: sets {what} needs a name");
            }
        };
        match op {
            SetOp::Apply => match &name {
                Some(n) => self.apply_set(n, bus),
                None => need("apply"),
            },
            SetOp::Save => match &name {
                Some(n) => self.save_set(n, seed, bus),
                None => need("save"),
            },
            SetOp::Delete => match &name {
                Some(n) => self.delete_set(n, bus),
                None => need("delete"),
            },
            SetOp::Next => self.step_set(1, bus),
            SetOp::Previous => self.step_set(-1, bus),
            SetOp::Random => self.random_set(bus),
        }
    }

    /// One pick per placed monitor; a missing picture leaves that monitor's
    /// pick alone. An unknown name (a rule naming a set not saved yet) is a
    /// notice.
    pub(crate) fn apply_set(&mut self, name: &str, bus: &Bus) {
        let Some(set) = self.sets().into_iter().find(|s| s.name == name) else {
            eprintln!("wallpaper: no set named {name:?}");
            bus.publish(Event::Notice {
                summary: "Wallpaper: no such set".into(),
                body: format!("No wallpaper set is named {name:?}."),
            });
            return;
        };
        let placed: BTreeMap<String, String> = place(&set.pictures, &self.monitors, &self.roles)
            .into_iter()
            .filter(|(_, p)| Path::new(p).is_file())
            .collect();
        for (m, p) in &placed {
            self.picks.monitors.insert(m.clone(), p.clone());
        }
        self.picks.set = Some(set.name);
        self.picks.set_applied = placed;
        self.save();
        self.restart_timer();
        self.update_list(self.list.clone(), bus);
    }

    /// What every connected monitor shows now (its pick), left to right.
    fn save_set(&mut self, name: &str, seed: Option<String>, bus: &Bus) {
        let name = name.trim();
        if name.is_empty() {
            eprintln!("wallpaper: a set needs a name");
            return;
        }
        if self.cfg.sets.iter().any(|s| s.name == name) {
            eprintln!("wallpaper: the set {name:?} is declared in the config");
            return;
        }
        let mut monitors = self.monitors.clone();
        monitors.sort_by_key(|m| (m.x, m.name.clone()));
        let mut applied = BTreeMap::new();
        let pictures: Vec<SavedPicture> = monitors
            .iter()
            .filter_map(|m| {
                let path = self.picked(&m.name)?;
                applied.insert(m.name.clone(), path.clone());
                Some(SavedPicture {
                    monitor: key_for(m, &self.monitors, &self.roles),
                    path,
                })
            })
            .collect();
        if pictures.is_empty() {
            eprintln!("wallpaper: no pictures shown, nothing to save");
            return;
        }
        let set = SavedSet {
            name: name.into(),
            pictures,
            seed: seed.filter(|s| !s.trim().is_empty()),
        };
        match self.picks.sets.iter_mut().find(|s| s.name == name) {
            Some(old) => *old = set,
            None => self.picks.sets.push(set),
        }
        self.picks.set = Some(name.into());
        self.picks.set_applied = applied;
        self.save();
        self.update_list(self.list.clone(), bus);
    }

    fn delete_set(&mut self, name: &str, bus: &Bus) {
        if self.cfg.sets.iter().any(|s| s.name == name) {
            eprintln!("wallpaper: the set {name:?} is declared in the config");
            return;
        }
        let before = self.picks.sets.len();
        self.picks.sets.retain(|s| s.name != name);
        if self.picks.sets.len() == before {
            eprintln!("wallpaper: no saved set named {name:?}");
            return;
        }
        if self.picks.set.as_deref() == Some(name) {
            self.picks.set = None;
            self.picks.set_applied.clear();
        }
        self.save();
        self.update_list(self.list.clone(), bus);
    }

    /// The names next/previous/random choose from: during a share, no set
    /// with a private picture.
    fn steppable(&self) -> Vec<String> {
        let private = self.cfg.private_folders(&self.picks);
        let dir = self.cfg.dir_path();
        let safe = self.safe();
        self.sets()
            .into_iter()
            .filter(|s| {
                !safe
                    || !s
                        .pictures
                        .iter()
                        .any(|p| super::is_private(&p.path, &dir, &private))
            })
            .map(|s| s.name)
            .collect()
    }

    fn step_set(&mut self, delta: isize, bus: &Bus) {
        let names = self.steppable();
        if names.is_empty() {
            return;
        }
        let n = names.len() as isize;
        let next = match names
            .iter()
            .position(|s| Some(s) == self.picks.set.as_ref())
        {
            Some(i) => (i as isize + delta).rem_euclid(n) as usize,
            None if delta > 0 => 0,
            None => names.len() - 1,
        };
        let name = names[next].clone();
        self.apply_set(&name, bus);
    }

    fn random_set(&mut self, bus: &Bus) {
        let names: Vec<String> = self
            .steppable()
            .into_iter()
            .filter(|s| Some(s) != self.picks.set.as_ref())
            .collect();
        if names.is_empty() {
            return;
        }
        let name = names[self.rng.usize(..names.len())].clone();
        self.apply_set(&name, bus);
    }

    /// Monitors or roles changed: an unchanged set is placed again (a
    /// monitor plugged in gets its picture); one changed by hand is left.
    pub(crate) fn follow_monitors(&mut self, bus: &Bus) {
        let Some(name) = self.picks.set.clone() else {
            return;
        };
        if !self.set_changed().is_empty() || self.monitors.is_empty() {
            return;
        }
        let Some(set) = self.sets().into_iter().find(|s| s.name == name) else {
            return;
        };
        let placed: BTreeMap<String, String> = place(&set.pictures, &self.monitors, &self.roles)
            .into_iter()
            .filter(|(_, p)| Path::new(p).is_file())
            .collect();
        let fresh = placed
            .iter()
            .any(|(m, p)| self.picks.monitors.get(m) != Some(p));
        if !fresh {
            return;
        }
        for (m, p) in &placed {
            self.picks.monitors.insert(m.clone(), p.clone());
        }
        self.picks.set_applied = placed;
        self.save();
        self.update_list(self.list.clone(), bus);
    }
}

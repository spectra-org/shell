//! The layouts in the loop: whether they are on, `layouts.json`, the
//! `layouts` state part and the moves on the bus.

use std::path::PathBuf;
use std::time::{Duration, Instant};

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{LayoutsInfo, Snapshot, is_panel};

use super::{Store, Tracker};

/// A placement is written once it stayed this long (a set change at once).
const SETTLE: Duration = Duration::from_secs(60);

pub struct Keep {
    tracker: Tracker,
    cfg: Option<bool>,
    panel_seen: bool,
    path: PathBuf,
    dirty: bool,
    saved_at: Option<Instant>,
    last: Option<LayoutsInfo>,
}

impl Keep {
    pub fn load(cfg: Option<bool>, path: PathBuf) -> Keep {
        let store: Store = if cfg == Some(false) {
            Store::default()
        } else {
            spectra_core::choices::load(&path, "monitors: layouts")
        };
        Keep {
            tracker: Tracker::new(store),
            cfg,
            panel_seen: false,
            path,
            dirty: false,
            saved_at: None,
            last: None,
        }
    }

    /// `[monitors] layouts`, else on once a laptop panel was seen.
    fn on(&self) -> bool {
        self.cfg.unwrap_or(self.panel_seen)
    }

    /// Whether it moved workspaces back (a known set restored).
    pub fn snapshot(&mut self, snap: &Snapshot, bus: &Bus) -> bool {
        self.panel_seen |= snap.monitors.iter().any(|m| is_panel(&m.name));
        let mut moved = false;
        if self.on() {
            let step = self.tracker.observe(snap);
            if !step.moves.is_empty() {
                moved = true;
                bus.publish(Event::MoveWorkspaces(step.moves));
            }
            self.dirty |= step.dirty;
            let settled = self.saved_at.is_none_or(|t| t.elapsed() >= SETTLE);
            if self.dirty && (step.changed || settled) {
                self.save();
            }
        }
        self.publish(bus);
        moved
    }

    pub fn forget(&mut self, which: &str, bus: &Bus) {
        if self.tracker.forget(which) {
            self.save();
        } else {
            eprintln!("monitors: no layout {which:?}");
        }
        self.publish(bus);
    }

    /// Before the daemon stops: what has not been written yet.
    pub fn flush(&mut self) {
        if self.dirty && self.on() {
            self.save();
        }
    }

    fn save(&mut self) {
        spectra_core::choices::save(&self.path, &self.tracker.store, "monitors: layouts");
        self.dirty = false;
        self.saved_at = Some(Instant::now());
    }

    fn publish(&mut self, bus: &Bus) {
        let info = self.tracker.info(self.on());
        if self.last.as_ref() != Some(&info) {
            self.last = Some(info.clone());
            bus.publish(Event::slice(info));
        }
    }
}

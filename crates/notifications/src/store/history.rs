//! History: the cap, what survives a restart and its JSON on disk.

use serde::Deserialize;
use spectra_core::model::Notif;

use super::{Reason, Store};

pub const HISTORY_CAP: usize = 500;

/// What survives a restart: the history and the next id to hand out.
#[derive(Default)]
pub struct Saved {
    pub next_id: u32,
    pub items: Vec<Notif>,
}

impl Store {
    /// Entries pushed out of the history are gone for good: an app that still
    /// holds one open is told it expired.
    pub(super) fn cap_history(&mut self) {
        let dropped: Vec<u32> = self
            .history
            .drain(HISTORY_CAP.min(self.history.len())..)
            .map(|n| n.id)
            .collect();
        for id in dropped {
            self.hide(id);
            self.close(id, Reason::Expired);
        }
    }

    /// Drops the image and icon of history entries that `gone` says no
    /// longer exist, so their cards fall back to the app's icon.
    pub fn forget_pictures(&mut self, gone: impl Fn(&str) -> bool) {
        for n in &mut self.history {
            if n.image.as_deref().is_some_and(&gone) {
                n.image = None;
            }
            if gone(&n.icon) {
                n.icon.clear();
            }
        }
    }

    pub fn history(&self) -> &[Notif] {
        &self.history
    }
}

#[derive(Deserialize)]
#[serde(untagged)]
enum Disk {
    Object {
        /// Missing means unknown, not corrupt: the history still sets a floor.
        #[serde(default)]
        next_id: u32,
        items: Vec<Notif>,
    },
    /// The older format: the history alone, a bare array.
    Legacy(Vec<Notif>),
}

/// Parse persisted state; bad JSON yields an empty one.
pub fn load(json: &str) -> Saved {
    match serde_json::from_str(json) {
        Ok(Disk::Object { next_id, items }) => Saved { next_id, items },
        Ok(Disk::Legacy(items)) => Saved { next_id: 0, items },
        Err(_) => Saved::default(),
    }
}

pub fn save(next_id: u32, items: &[Notif]) -> String {
    serde_json::json!({ "next_id": next_id, "items": items }).to_string()
}

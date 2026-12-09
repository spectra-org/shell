//! Popups: what is on screen, their deadlines, dismiss, expiry, DND quiet.

use spectra_core::model::{Notif, Urgency};

use super::{Reason, Store};

pub(super) struct Popup {
    pub(super) notif: Notif,
    /// Monotonic ms; `None` = never expires (or held).
    pub(super) deadline: Option<u64>,
    /// How long it stays once shown or let go; `None` = until closed.
    pub(super) timeout: Option<u64>,
}

impl Store {
    pub(super) fn hide(&mut self, id: u32) -> bool {
        let before = self.popups.len();
        self.popups.retain(|p| p.notif.id != id);
        self.popups.len() != before
    }

    /// The user closed the popup.
    pub fn dismiss(&mut self, id: u32) {
        self.hide(id);
        self.close(id, Reason::Dismissed);
    }

    /// Hides due popups. A stored entry stays open; one that was never stored
    /// (transient, `popup_only`) has nowhere to live on, so its app is told.
    pub fn expire_due(&mut self, now_ms: u64) {
        let mut due = Vec::new();
        self.popups.retain(|p| match p.deadline {
            Some(d) if d <= now_ms => {
                due.push(p.notif.id);
                false
            }
            _ => true,
        });
        self.expired(due);
    }

    /// Do not disturb: every popup but the critical ones expires now
    /// (as `expire_due`: stored ones stay open in history).
    pub fn quiet(&mut self) {
        let mut due = Vec::new();
        self.popups.retain(|p| {
            let keep = p.notif.urgency == Urgency::Critical;
            if !keep {
                due.push(p.notif.id);
            }
            keep
        });
        self.expired(due);
    }

    /// Popups that just left the screen on their own: a stored entry stays
    /// open; one that was never stored (transient, `popup_only`) has nowhere
    /// to live on, so its app is told.
    fn expired(&mut self, ids: Vec<u32>) {
        for id in ids {
            if !self.history.iter().any(|n| n.id == id) {
                self.close(id, Reason::Expired);
            }
        }
    }

    /// Holds a popup on screen (`on`: no deadline) or lets it go with its
    /// whole timeout from `now_ms`. Returns whether it is shown.
    pub fn hold(&mut self, id: u32, on: bool, now_ms: u64) -> bool {
        let Some(p) = self.popups.iter_mut().find(|p| p.notif.id == id) else {
            return false;
        };
        p.deadline = if on {
            None
        } else {
            p.timeout.map(|t| now_ms + t)
        };
        true
    }

    pub fn next_deadline(&self) -> Option<u64> {
        self.popups.iter().filter_map(|p| p.deadline).min()
    }

    pub fn popups(&self, sharing: bool) -> Vec<Notif> {
        if sharing {
            return Vec::new();
        }
        self.popups.iter().map(|p| p.notif.clone()).collect()
    }
}

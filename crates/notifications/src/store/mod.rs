//! Notification store: popups with deadlines, capped history and
//! the set of ids the sending apps still hold open.
//! Pure logic: no I/O, no clock; time is passed in.

mod history;
mod popups;

use serde::Deserialize;
use spectra_core::model::{Notif, NotifAction, Urgency};

use crate::server::RawImage;
use popups::Popup;

pub use history::{HISTORY_CAP, Saved, load, save};

/// What a matching rule does with a notification.
#[derive(Deserialize, Clone, Copy, Debug, PartialEq, Eq, Default, schemars::JsonSchema)]
#[serde(rename_all = "snake_case")]
pub enum RuleAction {
    #[default]
    Default,
    Ignore,
    PopupOnly,
    KeepAll,
}

/// The `NotificationClosed` reason code.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Reason {
    Expired = 1,
    Dismissed = 2,
    Closed = 3,
}

/// A notification as received from D-Bus, before an id is assigned.
#[derive(Clone, Debug)]
pub struct Incoming {
    pub app: String,
    pub replaces_id: u32,
    pub icon: String,
    pub summary: String,
    pub body: String,
    pub actions: Vec<NotifAction>,
    pub urgency: Urgency,
    pub image: Option<String>,
    pub transient: bool,
    pub desktop_entry: Option<String>,
    pub category: Option<String>,
    /// The device it was forwarded from (KDE Connect).
    pub origin: Option<String>,
    /// Raw `image-data` hint; beats `image` (spec precedence).
    pub image_data: Option<RawImage>,
    /// Milliseconds; `-1` default, `0` never.
    pub expire_timeout: i32,
    /// The sending process (D-Bus), for focusing its window on a click.
    /// Kept in memory only, never in history.
    pub pid: Option<u32>,
    /// The sender's unique bus name: `NotificationReplied` goes to it
    /// alone. Memory only.
    pub sender: Option<String>,
    /// `x-kde-reply-placeholder-text`.
    pub reply_placeholder: Option<String>,
}

pub struct Store {
    default_timeout_ms: u64,
    next_id: u32,
    popups: Vec<Popup>,
    history: Vec<Notif>,
    /// Ids the sending app has not yet been told are closed.
    open: Vec<u32>,
    signals: Vec<(u32, Reason)>,
}

impl Store {
    pub fn new(default_timeout_ms: u64, saved: Saved) -> Self {
        let mut history = saved.items;
        history.truncate(HISTORY_CAP);
        // Nothing is open after a restart, so nothing offers actions.
        for n in &mut history {
            n.actions.clear();
        }
        let next_id = history
            .iter()
            .map(|n| n.id + 1)
            .fold(saved.next_id.max(1), u32::max);
        Self {
            default_timeout_ms,
            next_id,
            popups: Vec::new(),
            history,
            open: Vec::new(),
            signals: Vec::new(),
        }
    }

    /// For saving: ids stay unique across clears and restarts.
    pub fn next_id(&self) -> u32 {
        self.next_id
    }

    fn alloc_id(&mut self) -> u32 {
        let id = self.next_id;
        self.next_id += 1;
        id
    }

    /// A `replaces_id` naming an open id, a popup or a history entry keeps its
    /// id; an unknown one is new. `rule` decides what is stored. The
    /// popup is (re)shown with a restarted deadline.
    pub fn notify(&mut self, inc: Incoming, rule: RuleAction, now_ms: u64, now_unix: u64) -> u32 {
        let known = inc.replaces_id != 0
            && (self.open.contains(&inc.replaces_id)
                || self.popups.iter().any(|p| p.notif.id == inc.replaces_id)
                || self.history.iter().any(|n| n.id == inc.replaces_id));
        let id = if known {
            inc.replaces_id
        } else {
            self.alloc_id()
        };
        if rule == RuleAction::Ignore {
            return id;
        }
        let timeout = match inc.expire_timeout {
            0 => None,
            -1 if inc.urgency == Urgency::Critical => None,
            t if t > 0 => Some(t as u64),
            _ => Some(self.default_timeout_ms),
        };
        let deadline = timeout.map(|t| now_ms + t);
        let notif = Notif {
            id,
            app: inc.app,
            summary: inc.summary,
            body: inc.body,
            icon: inc.icon,
            image: inc.image,
            urgency: inc.urgency,
            actions: inc.actions,
            time: now_unix,
            desktop_entry: inc.desktop_entry,
            category: inc.category,
            reply_placeholder: inc.reply_placeholder,
            origin: inc.origin,
        };
        if !(inc.transient || rule == RuleAction::PopupOnly) {
            if rule == RuleAction::KeepAll {
                // The old entry stays in the list under a fresh id.
                if let Some(i) = self.history.iter().position(|n| n.id == id) {
                    self.history[i].id = self.alloc_id();
                    self.history[i].actions.clear();
                }
            } else {
                self.history.retain(|n| n.id != id);
            }
            self.history.insert(0, notif.clone());
            self.cap_history();
        }
        if !self.open.contains(&id) {
            self.open.push(id);
        }
        let popup = Popup {
            notif,
            deadline,
            timeout,
        };
        match self.popups.iter().position(|p| p.notif.id == id) {
            Some(i) => self.popups[i] = popup,
            None => self.popups.insert(0, popup),
        }
        id
    }

    /// Takes `id` out of the open set and clears its history actions. Queues
    /// `reason` only if it was open: a closed id never gets a second signal.
    fn close(&mut self, id: u32, reason: Reason) -> bool {
        if let Some(n) = self.history.iter_mut().find(|n| n.id == id) {
            n.actions.clear();
        }
        let Some(i) = self.open.iter().position(|&o| o == id) else {
            return false;
        };
        self.open.remove(i);
        self.signals.push((id, reason));
        true
    }

    /// The user removed the entry from the panel. Returns whether anything changed.
    pub fn delete(&mut self, id: u32) -> bool {
        let hidden = self.hide(id);
        let before = self.history.len();
        self.history.retain(|n| n.id != id);
        let removed = self.history.len() != before;
        self.close(id, Reason::Dismissed) || hidden || removed
    }

    /// The app called `CloseNotification`.
    pub fn app_close(&mut self, id: u32) {
        self.hide(id);
        self.close(id, Reason::Closed);
    }

    /// True if `id` is open and offers `key`; it is then closed and leaves
    /// history (handled). The caller sends `ActionInvoked` before draining
    /// the signals.
    pub fn invoke(&mut self, id: u32, key: &str) -> bool {
        let offered = self.offers(id, key);
        if offered {
            self.hide(id);
            self.history.retain(|n| n.id != id);
            self.close(id, Reason::Dismissed);
        }
        offered
    }

    /// A click on the notification: returns whether it is open and
    /// offers the `default` action (the caller sends `ActionInvoked` before
    /// draining the signals). Either way it is handled: the popup goes, it
    /// is closed, and it leaves history unless `keep` (then its actions are
    /// cleared). Unknown ids change nothing.
    pub fn activate(&mut self, id: u32, keep: bool) -> bool {
        let offered = self.offers(id, "default");
        if keep {
            self.hide(id);
            self.close(id, Reason::Dismissed);
        } else {
            self.delete(id);
        }
        offered
    }

    /// Whether `id` is open and offers `key`.
    fn offers(&self, id: u32, key: &str) -> bool {
        let has = |actions: &[NotifAction]| actions.iter().any(|a| a.key == key);
        self.open.contains(&id)
            && (self
                .popups
                .iter()
                .any(|p| p.notif.id == id && has(&p.notif.actions))
                || self.history.iter().any(|n| n.id == id && has(&n.actions)))
    }

    pub fn clear(&mut self) {
        self.history.clear();
        self.popups.clear();
        for id in std::mem::take(&mut self.open) {
            self.signals.push((id, Reason::Dismissed));
        }
    }

    pub fn take_signals(&mut self) -> Vec<(u32, Reason)> {
        std::mem::take(&mut self.signals)
    }
}

#[cfg(test)]
mod tests;

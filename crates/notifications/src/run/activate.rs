//! A click on a notification: the app's default action (after the
//! activation token, if any), closed and out of history, then a request to
//! focus the app's window (matched in crates/hyprland).

use spectra_core::bus::Event;
use spectra_core::model::{FocusHow, FocusRequest};

use super::state::State;
use crate::server::Signals;

/// More remembered pids than this: the ones no longer shown are dropped.
const PIDS_CAP: usize = 256;

impl State {
    /// The sender's pid and bus name, kept while the notification shows.
    pub(super) fn remember(&mut self, id: u32, pid: Option<u32>, sender: Option<String>) {
        match pid {
            Some(p) => self.pids.insert(id, p),
            None => self.pids.remove(&id),
        };
        match sender {
            Some(s) => self.senders.insert(id, s),
            None => self.senders.remove(&id),
        };
        if self.pids.len().max(self.senders.len()) > PIDS_CAP {
            let shown: Vec<u32> = self
                .store
                .history()
                .iter()
                .chain(self.store.popups(false).iter())
                .map(|n| n.id)
                .collect();
            self.pids.retain(|id, _| shown.contains(id));
            self.senders.retain(|id, _| shown.contains(id));
        }
    }

    pub(super) async fn activate(
        &mut self,
        id: u32,
        classes: Vec<String>,
        token: Option<String>,
        sig: &Signals,
    ) {
        if self.store.activate(id, self.keep_clicked) {
            if let Some(t) = token.as_deref().filter(|t| !t.is_empty()) {
                sig.token(id, t).await;
            }
            sig.invoked(id, "default").await;
        }
        self.flush(sig).await;
        let pid = if self.keep_clicked {
            self.pids.get(&id).copied()
        } else {
            self.pids.remove(&id)
        };
        if self.focus == FocusHow::None || (pid.is_none() && classes.is_empty()) {
            return;
        }
        self.bus.publish(Event::FocusApp(FocusRequest {
            pid,
            classes,
            how: self.focus,
        }));
    }
}

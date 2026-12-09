//! An inline reply typed in a card: `NotificationReplied` to the sender
//! alone, then closed (dismissed by the user) and out of history, as
//! Plasma does. The text is passed through, never logged or kept.

use super::state::State;
use crate::server::Signals;

/// KDE's action key for a notification that takes a reply.
pub(super) const KEY: &str = "inline-reply";

impl State {
    /// Ignored with `[notifications] reply` off, for an empty text (KDE
    /// takes an empty reply as "open my own reply window"), and for a
    /// notification that is closed or offers no `inline-reply`.
    pub(super) async fn reply(&mut self, id: u32, text: &str, sig: &Signals) {
        if !self.reply || text.trim().is_empty() {
            return;
        }
        if self.store.invoke(id, KEY) {
            let to = self.senders.remove(&id);
            self.pids.remove(&id);
            sig.replied(id, text, to.as_deref()).await;
            self.flush(sig).await;
        }
    }
}

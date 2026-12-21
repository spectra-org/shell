//! The loop's state: store, privacy flags, last published values, the
//! pending save; applies rules and images on notify and DND on events.

use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{FocusHow, Notif};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::time::Instant;

use super::unix_now;
use crate::Config;
use crate::images;
use crate::policy::dnd::Dnd;
use crate::policy::rules::{self, Rule};
use crate::server::Signals;
use crate::store::{self, RuleAction, Saved, Store};

const SAVE_DEBOUNCE: Duration = Duration::from_millis(1000);

pub(super) struct State {
    pub(super) bus: Bus,
    pub(super) store: Store,
    /// `privacy.notifications` as the modes resolve it (127; the sharing
    /// preset holds it from the first moment of a share).
    private: bool,
    /// Bus lagged: a privacy change may be missed, so hide until the next one.
    pub(super) lagged: bool,
    /// Last published popups.
    shown: Vec<Notif>,
    /// Last published history.
    pub(super) history: Arc<Vec<Notif>>,
    path: PathBuf,
    /// Where `image-data` hints are stored as PNGs.
    cache_dir: PathBuf,
    rules: Vec<Rule>,
    /// Do not disturb and the published settings.
    pub(super) dnd: Dnd,
    pub(super) save_at: Option<Instant>,
    /// `next_id` as last written (or loaded), to notice ids spent on
    /// notifications that never reach history.
    saved_next_id: u32,
    /// Zero point of the store's monotonic milliseconds.
    pub(super) start: Instant,
    /// How a click brings the app's window, and whether it stays in
    /// history.
    pub(super) focus: FocusHow,
    pub(super) keep_clicked: bool,
    /// Whether a popup closed with × stays in history.
    pub(super) keep_dismissed: bool,
    /// The sender's pid per notification id, memory only.
    pub(super) pids: HashMap<u32, u32>,
    /// The sender's unique bus name per id (`NotificationReplied` goes
    /// there alone), memory only.
    pub(super) senders: HashMap<u32, String>,
    /// `[notifications] reply`.
    pub(super) reply: bool,
    /// Spectra's own notices with buttons: id -> the tag a press goes
    /// back with (`Event::NoticeInvoked`), memory only.
    own: HashMap<u32, String>,
}

impl State {
    /// Loads history from `path`; published once the name is ours.
    pub(super) fn load(
        bus: Bus,
        cfg: Config,
        path: PathBuf,
        cache_dir: PathBuf,
        dnd: Dnd,
    ) -> State {
        let mut store = Store::new(cfg.default_timeout_ms, load_saved(&path));
        store.forget_pictures(images::gone);
        let history = Arc::new(store.history().to_vec());
        let saved_next_id = store.next_id();
        let reply = cfg.reply;
        let (focus, keep_clicked, keep_dismissed) = (
            cfg.focus,
            cfg.history.keep_clicked,
            cfg.history.keep_dismissed,
        );
        State {
            focus,
            keep_clicked,
            keep_dismissed,
            pids: HashMap::new(),
            senders: HashMap::new(),
            own: HashMap::new(),
            reply,
            bus,
            store,
            cache_dir,
            rules: cfg.rules,
            dnd,
            private: false,
            lagged: false,
            shown: Vec::new(),
            history,
            path,
            save_at: None,
            saved_next_id,
            start: Instant::now(),
        }
    }

    /// Sends the queued `NotificationClosed` signals.
    pub(super) async fn flush(&mut self, sig: &Signals) {
        for (id, reason) in self.store.take_signals() {
            sig.closed(id, reason as u32).await;
        }
    }

    /// Applies the rules and caches a raw image before storing.
    pub(super) fn notify(&mut self, mut inc: store::Incoming) -> u32 {
        let rule = rules::decide(&self.rules, &inc);
        // Synchronous: the image is bounded by the D-Bus message limit and
        // validated before any allocation. On failure `image-path` stays.
        if rule != RuleAction::Ignore
            && let Some(raw) = inc.image_data.take()
            && let Some(path) = images::store(&self.cache_dir, &raw)
        {
            inc.image = Some(path.to_string_lossy().into_owned());
        }
        let (pid, sender) = (inc.pid, inc.sender.take());
        let id = self.store.notify(inc, rule, self.now_ms(), unix_now());
        self.remember(id, pid, sender);
        // DND: stored as usual, but only a critical one pops up.
        if self.dnd.on() {
            self.store.quiet();
        }
        id
    }

    pub(super) fn now_ms(&self) -> u64 {
        self.start.elapsed().as_millis() as u64
    }

    /// Returns whether the event was ours (so state may have changed).
    pub(super) async fn on_event(&mut self, ev: Event, sig: &Signals) -> bool {
        match ev {
            Event::Notice { summary, body } => {
                self.notify(notice(summary, body));
                self.flush(sig).await;
            }
            Event::NoticeActions {
                summary,
                body,
                tag,
                actions,
            } => {
                let mut n = notice(summary, body);
                n.actions = actions
                    .into_iter()
                    .map(|(key, label)| spectra_core::model::NotifAction { key, label })
                    .collect();
                let id = self.notify(n);
                self.own.insert(id, tag);
                self.flush(sig).await;
            }
            Event::Settings { feature, values } if feature == "privacy" => {
                self.private = spectra_core::reactions::get(&values, "notifications", false);
                self.lagged = false;
            }
            Event::Settings { feature, values } if feature == "notifications" => {
                let held = spectra_core::reactions::get(&values, "dnd", false);
                if self.dnd.hold(held) && self.dnd.on() {
                    self.store.quiet();
                    self.flush(sig).await;
                }
            }
            Event::Action { kind, params, .. } if kind == "notifications.dnd" => {
                let Ok(p) = serde_json::from_value::<crate::feature::DndParams>(params) else {
                    return false;
                };
                if self.dnd.set(p.set) && self.dnd.on() {
                    self.store.quiet();
                    self.flush(sig).await;
                }
            }
            Event::Client(ClientMsg::Dnd { set: change }) => {
                if self.dnd.set(change) && self.dnd.on() {
                    self.store.quiet();
                    self.flush(sig).await;
                }
            }
            Event::Client(ClientMsg::Dismiss { id }) => {
                // ×: out of history too, unless keep_dismissed.
                if self.keep_dismissed {
                    self.store.dismiss(id);
                } else {
                    self.store.delete(id);
                }
                self.flush(sig).await;
            }
            Event::Client(ClientMsg::Delete { id }) => {
                self.store.delete(id);
                self.flush(sig).await;
            }
            Event::Client(ClientMsg::Invoke { id, action }) => {
                // Closed or restored-from-history actions are ignored.
                if self.store.invoke(id, &action) {
                    if let Some(tag) = self.own.remove(&id) {
                        self.bus.publish(Event::NoticeInvoked {
                            tag,
                            action: action.clone(),
                        });
                    }
                    sig.invoked(id, &action).await;
                    self.flush(sig).await;
                }
            }
            Event::Client(ClientMsg::Reply { id, text }) => {
                self.reply(id, text.as_str(), sig).await;
            }
            Event::Client(ClientMsg::PopupHold { id, on }) => {
                let now = self.now_ms();
                self.store.hold(id, on, now);
            }
            Event::Client(ClientMsg::Activate { id, classes, token }) => {
                self.activate(id, classes, token, sig).await;
            }
            Event::Client(ClientMsg::Clear) => {
                self.store.clear();
                self.flush(sig).await;
            }
            _ => return false,
        }
        true
    }

    /// Publishes what changed and schedules a save for history changes.
    pub(super) fn sync(&mut self) {
        let popups = self.store.popups(self.private || self.lagged);
        if popups != self.shown {
            self.shown = popups.clone();
            self.bus.publish(Event::slice(popups));
        }
        if self.store.history() != self.history.as_slice() {
            // Files go without an event (a screenshot's temp file): checked
            // whenever the history is sent anyway.
            self.store.forget_pictures(images::gone);
            self.history = Arc::new(self.store.history().to_vec());
            self.bus
                .publish(Event::HistoryChanged(self.history.clone()));
            // Fixed window from the first change: a steady stream cannot
            // postpone the write forever.
            self.save_at
                .get_or_insert_with(|| Instant::now() + SAVE_DEBOUNCE);
        }
        // Ids spent on ignored/popup_only/transient notifications must
        // survive a restart too.
        if self.store.next_id() != self.saved_next_id {
            self.save_at
                .get_or_insert_with(|| Instant::now() + SAVE_DEBOUNCE);
        }
    }

    pub(super) fn save(&mut self) {
        self.save_at = None;
        let next_id = self.store.next_id();
        if let Err(e) =
            spectra_core::fsutil::write_atomic(&self.path, &store::save(next_id, &self.history))
        {
            eprintln!("notifications: saving {} failed: {e}", self.path.display());
            return;
        }
        self.saved_next_id = next_id;
        // Keep what history or a showing popup still references.
        let keep: HashSet<PathBuf> = self
            .history
            .iter()
            .chain(self.store.popups(false).iter())
            .filter_map(|n| n.image.as_deref().map(PathBuf::from))
            .filter(|p| p.parent() == Some(self.cache_dir.as_path()))
            .collect();
        images::prune(&self.cache_dir, &keep);
    }
}

/// Daemon shutdown aborts the module (and so drops this): write a pending
/// save instead of losing up to a second of history.
impl Drop for State {
    fn drop(&mut self) {
        if self.save_at.is_some() {
            self.save();
        }
    }
}

fn load_saved(path: &Path) -> Saved {
    match std::fs::read_to_string(path) {
        Ok(s) => {
            let saved = store::load(&s);
            if saved.items.is_empty() && saved.next_id == 0 && s.trim() != "[]" {
                eprintln!(
                    "notifications: {} is unreadable; starting with empty history",
                    path.display()
                );
                let bak = path.with_extension("json.corrupt");
                if let Err(e) = std::fs::rename(path, &bak) {
                    eprintln!("notifications: could not keep {}: {e}", bak.display());
                }
            }
            saved
        }
        Err(e) => {
            eprintln!(
                "notifications: no history at {} ({e}); starting empty",
                path.display()
            );
            Saved::default()
        }
    }
}

/// A notification from Spectra itself (`Event::Notice`).
pub(super) fn notice(summary: String, body: String) -> store::Incoming {
    store::Incoming {
        app: "Spectra".into(),
        replaces_id: 0,
        icon: "dialog-warning".into(),
        summary,
        body,
        actions: Vec::new(),
        urgency: spectra_core::model::Urgency::Normal,
        image: None,
        transient: false,
        desktop_entry: None,
        origin: None,
        category: None,
        image_data: None,
        expire_timeout: -1,
        pid: None,
        sender: None,
        reply_placeholder: None,
    }
}

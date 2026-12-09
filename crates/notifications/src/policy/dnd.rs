//! Do not disturb: its state file and the published notifications info
//! (history look and place from the config, plus the DND state).

use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{DndChange, HistoryInfo, NotificationsInfo};

/// The state file next to the history: `<state dir>/dnd.json`.
pub fn path_beside(history: &Path) -> PathBuf {
    history.with_file_name("dnd.json")
}

#[derive(Serialize, Deserialize, Default)]
struct Disk {
    dnd: bool,
}

/// Missing means off; an unreadable file is logged and means off.
fn load(path: &Path) -> bool {
    match std::fs::read_to_string(path) {
        Ok(s) => match serde_json::from_str::<Disk>(&s) {
            Ok(d) => d.dnd,
            Err(e) => {
                eprintln!(
                    "notifications: {} is unreadable ({e}); do not disturb off",
                    path.display()
                );
                false
            }
        },
        Err(_) => false,
    }
}

/// The DND state, kept in its file and published with the history settings.
#[derive(Clone)]
pub struct Dnd {
    bus: Bus,
    path: PathBuf,
    /// The user's own switch (`spectra dnd`, a rule's action): saved.
    user: bool,
    /// `notifications.dnd` held by an active mode (127): not saved, so DND
    /// returns to the user's own state when the mode ends.
    held: bool,
    info: NotificationsInfo,
}

impl Dnd {
    pub fn load(bus: Bus, history: HistoryInfo, path: PathBuf) -> Dnd {
        let dnd = load(&path);
        Dnd {
            bus,
            path,
            user: dnd,
            held: false,
            info: NotificationsInfo {
                history,
                dnd,
                reply: false,
            },
        }
    }

    /// Whether cards offer inline replies (`[notifications] reply`).
    pub fn with_reply(mut self, on: bool) -> Dnd {
        self.info.reply = on;
        self
    }

    /// A mode holds DND on (or lets go); returns whether DND changed.
    pub fn hold(&mut self, on: bool) -> bool {
        self.held = on;
        self.refresh()
    }

    fn refresh(&mut self) -> bool {
        let on = self.user || self.held;
        if on == self.info.dnd {
            return false;
        }
        self.info.dnd = on;
        self.publish();
        true
    }

    pub fn on(&self) -> bool {
        self.info.dnd
    }

    pub fn publish(&self) {
        self.bus.publish(Event::slice(self.info.clone()));
    }

    /// Applies `change`; on a change saves and publishes. Returns whether it
    /// changed. A failed save is logged: the state still applies until a
    /// restart.
    pub fn set(&mut self, change: DndChange) -> bool {
        let on = change.apply(self.user);
        if on == self.user {
            return false;
        }
        self.user = on;
        let json = serde_json::to_string(&Disk { dnd: on }).expect("serializable");
        if let Err(e) = spectra_core::fsutil::write_atomic(&self.path, &json) {
            eprintln!("notifications: saving {} failed: {e}", self.path.display());
        }
        self.refresh()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{HistoryLook, HistoryPlace};

    fn history() -> HistoryInfo {
        HistoryInfo {
            look: HistoryLook::Filters,
            place: HistoryPlace::Float,
            ..Default::default()
        }
    }

    #[test]
    fn missing_or_bad_file_is_off() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("dnd.json");
        assert!(!Dnd::load(Bus::new(), history(), p.clone()).on());
        std::fs::write(&p, "{bad").unwrap();
        assert!(!Dnd::load(Bus::new(), history(), p).on());
    }

    #[test]
    fn set_saves_publishes_and_survives_reload() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("spectra").join("dnd.json");
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let mut dnd = Dnd::load(bus.clone(), history(), p.clone());
        assert!(dnd.set(DndChange::Toggle));
        let want = NotificationsInfo {
            history: history(),
            dnd: true,
            reply: false,
        };
        assert_eq!(rx.try_recv().unwrap(), Event::slice(want));
        // No change: nothing published.
        assert!(!dnd.set(DndChange::On));
        assert!(rx.try_recv().is_err());
        assert!(Dnd::load(bus.clone(), history(), p.clone()).on());
        assert!(dnd.set(DndChange::Off));
        assert!(!Dnd::load(bus, history(), p).on());
    }

    #[test]
    fn a_held_dnd_ends_with_the_mode_and_is_never_saved() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("dnd.json");
        let mut dnd = Dnd::load(Bus::new(), history(), p.clone());
        assert!(dnd.hold(true) && dnd.on());
        assert!(
            !Dnd::load(Bus::new(), history(), p.clone()).on(),
            "not saved"
        );
        assert!(dnd.hold(false) && !dnd.on());
        // On by hand stays on after the mode.
        dnd.set(DndChange::On);
        assert!(!dnd.hold(true));
        assert!(!dnd.hold(false) && dnd.on());
    }

    #[test]
    fn beside_history() {
        assert_eq!(
            path_beside(Path::new("/s/spectra/notifications.json")),
            PathBuf::from("/s/spectra/dnd.json")
        );
    }
}

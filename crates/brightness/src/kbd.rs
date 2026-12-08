//! The keyboard backlight (166 KB) as `state.kbd_backlight`, and the
//! sysfs watches of it and of the panel: another tool's change (or the
//! firmware's hotkey) shows in the state, so the OSD follows it.

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{BrightnessChange, KbdBacklight};
use spectra_core::rt::sync::mpsc::UnboundedSender;

use crate::backlight::sysfs::{self, Watch};
use crate::detect::percent;
use crate::{Abort, Backend, Io, State, Writer, spawn_writer};

/// The name the keyboard's watch sends (never a monitor's).
const KEYBOARD: &str = "\u{0}keyboard";

/// Sends `name` on every write to the light's sysfs files.
fn watch(
    io: &Io,
    class: &'static str,
    dev: &str,
    name: String,
    tx: UnboundedSender<String>,
) -> Option<Abort> {
    let root = io.sysfs.clone()?;
    let mut w = match Watch::new(&root, class, dev) {
        Ok(w) => w,
        Err(e) => {
            eprintln!("brightness: watching {dev}: {e}");
            return None;
        }
    };
    Some(Abort(spectra_core::rt::spawn(async move {
        while w.changed().await.is_ok() {
            if tx.send(name.clone()).is_err() {
                return;
            }
        }
    })))
}

pub struct Kbd {
    dev: Option<String>,
    now: KbdBacklight,
    writer: Option<Writer>,
    _watch: Option<Abort>,
}

impl Kbd {
    /// The keyboard backlight from sysfs (none without sysfs or one).
    pub fn open(io: &Io, tx: UnboundedSender<String>) -> Kbd {
        let found = io.sysfs.as_deref().and_then(sysfs::keyboard);
        let Some(l) = found else {
            return Kbd {
                dev: None,
                now: KbdBacklight::default(),
                writer: None,
                _watch: None,
            };
        };
        let writer = spawn_writer("keyboard".into(), Backend::Kbd { dev: l.dev.clone() }, io);
        Kbd {
            _watch: watch(io, "leds", &l.dev, KEYBOARD.into(), tx),
            writer: Some(writer),
            now: KbdBacklight {
                level: l.cur,
                max: l.max,
            },
            dev: Some(l.dev),
        }
    }

    pub fn publish(&self, bus: &Bus) {
        bus.publish(Event::slice(self.now.clone()));
    }
}

impl State {
    pub(crate) fn kbd_set(&mut self, change: BrightnessChange) {
        let (Some(w), max) = (&self.kbd.writer, self.kbd.now.max) else {
            eprintln!("brightness: no keyboard backlight; request dropped");
            return;
        };
        let cur = i64::from(self.kbd.now.level);
        let next = match change {
            BrightnessChange::Value(v) => i64::from(v),
            BrightnessChange::Step(s) => cur + i64::from(s),
        }
        .clamp(0, i64::from(max)) as u32;
        w.tx.send_replace(next.min(255) as u8);
        if next != self.kbd.now.level {
            self.kbd.now.level = next;
            self.kbd.publish(&self.bus);
        }
    }

    /// The panel's watch, after a detection: on the backlight monitor, if any.
    pub(crate) fn watch_panel(&mut self) {
        let panel = self.backends.iter().find_map(|(n, b)| match b {
            Backend::Backlight { dev, .. } => Some((n.clone(), dev.clone())),
            _ => None,
        });
        self.panel_watch = panel.and_then(|(name, dev)| {
            watch(&self.io, "backlight", &dev, name, self.light_tx.clone())
        });
    }

    /// A light's sysfs file was written: read it, and publish what another
    /// tool changed. Our own writes read back the same (to rounding); the
    /// idle dim's are ignored.
    pub(crate) fn light_changed(&mut self, name: &str) {
        let Some(root) = self.io.sysfs.clone() else {
            return;
        };
        if name == KEYBOARD {
            let Some(l) = self
                .kbd
                .dev
                .as_deref()
                .and_then(|d| sysfs::read(&root, "leds", d))
            else {
                return;
            };
            if l.cur != self.kbd.now.level {
                self.kbd.now.level = l.cur;
                self.kbd.publish(&self.bus);
            }
            return;
        }
        match self.dimmed {
            Some(None) => return,
            Some(Some(t)) if spectra_core::rt::time::Instant::now() < t => return,
            _ => self.dimmed = None,
        }
        let Some(Backend::Backlight { dev, .. }) = self.backends.get(name) else {
            return;
        };
        let Some(pct) = sysfs::read(&root, "backlight", dev).and_then(|l| percent(l.cur, l.max))
        else {
            return;
        };
        let Some(&had) = self.values.get(name) else {
            return;
        };
        if had.abs_diff(pct) > 1 {
            let before = self.values.clone();
            self.values.insert(name.to_string(), pct);
            self.publish_if(&before);
        }
    }
}

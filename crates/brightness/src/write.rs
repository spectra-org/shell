//! How a value reaches a monitor or the keyboard: one worker per light that
//! keeps only the latest value, through logind or a command.

use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::watch;

use crate::{Io, detect};

/// How one monitor's brightness is controlled.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Backend {
    Ddc {
        bus: u32,
        max: u32,
    },
    /// A panel: `max` is its raw maximum (logind writes raw values).
    Backlight {
        dev: String,
        max: u32,
    },
    /// The keyboard: the value is a raw level, not a percent.
    Kbd {
        dev: String,
    },
}

impl Backend {
    /// What logind writes for `v`: (sysfs class, device, raw value).
    fn raw(&self, v: u8) -> Option<(&'static str, String, u32)> {
        match self {
            Backend::Ddc { .. } => None,
            Backend::Backlight { dev, max } => Some((
                "backlight",
                dev.clone(),
                ((u64::from(v) * u64::from(*max) + 50) / 100) as u32,
            )),
            Backend::Kbd { dev } => Some(("leds", dev.clone(), u32::from(v))),
        }
    }

    fn write_argv(&self, pct: u8) -> Vec<String> {
        match self {
            Backend::Ddc { bus, max } => {
                let raw = (u64::from(pct) * u64::from(*max) + 50) / 100;
                [
                    "ddcutil",
                    "--bus",
                    &bus.to_string(),
                    "setvcp",
                    "10",
                    &raw.to_string(),
                ]
                .map(String::from)
                .to_vec()
            }
            Backend::Backlight { dev, .. } => {
                ["brightnessctl", "-d", dev, "set", &format!("{pct}%")]
                    .map(String::from)
                    .to_vec()
            }
            Backend::Kbd { dev } => ["brightnessctl", "-d", dev, "set", &pct.to_string()]
                .map(String::from)
                .to_vec(),
        }
    }
}

/// One worker per monitor: while a write runs, later values replace the
/// pending one, so only the latest is written next. Dropping the `Writer`
/// aborts the worker, so a removed or replaced monitor never gets its
/// pending value (and a running command is killed via `kill_on_drop`).
pub(crate) struct Writer {
    pub(crate) tx: watch::Sender<u8>,
    task: JoinHandle<()>,
}

impl Drop for Writer {
    fn drop(&mut self) {
        self.task.abort();
    }
}

pub(crate) fn spawn_writer(name: String, backend: Backend, io: &Io) -> Writer {
    let (tx, mut rx) = watch::channel(0u8);
    let (runner, setter) = (io.runner.clone(), io.setter.clone());
    let task = spectra_core::rt::spawn(async move {
        // logind refused once (no session, an old logind): brightnessctl from then on.
        let mut logind = setter;
        while rx.changed().await.is_ok() {
            let v = *rx.borrow_and_update();
            if let Some((set, (class, dev, raw))) = logind.clone().zip(backend.raw(v)) {
                match set(class, dev, raw).await {
                    Ok(()) => continue,
                    Err(e) => {
                        eprintln!(
                            "brightness: {name}: logind refused ({e}); brightnessctl from now on"
                        );
                        logind = None;
                    }
                }
            }
            if let Err(e) = detect::call(&runner, backend.write_argv(v)).await {
                eprintln!("brightness: {name}: writing {v} failed: {e}");
            }
        }
    });
    Writer { tx, task }
}

/// Stops a spawned task when dropped.
pub(crate) struct Abort(pub JoinHandle<()>);

impl Drop for Abort {
    fn drop(&mut self) {
        self.0.abort();
    }
}

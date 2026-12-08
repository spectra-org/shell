//! The laptop's own lights: the panel's backlight and the keyboard's, read
//! from sysfs (and watched, so other tools' changes show) and written
//! through logind's Session.SetBrightness (no udev rule or root needed),
//! brightnessctl when logind refuses.

pub mod logind;
pub mod sysfs;

use std::io;
use std::path::PathBuf;
use std::sync::Arc;

use spectra_core::rt::BoxFuture;

use crate::Runner;

/// Writes a raw value: (sysfs class, device, value).
pub type Setter =
    Arc<dyn Fn(&'static str, String, u32) -> BoxFuture<'static, io::Result<()>> + Send + Sync>;

/// What the module reads and writes through.
#[derive(Clone)]
pub struct Io {
    /// Runs ddcutil and brightnessctl.
    pub runner: Runner,
    /// The sysfs root (`/sys`; `SPECTRA_SYSFS` moves it); `None`: no sysfs,
    /// brightnessctl finds the panel (the tests).
    pub sysfs: Option<PathBuf>,
    /// logind's SetBrightness; `None`: brightnessctl writes.
    pub setter: Option<Setter>,
}

impl Io {
    pub fn system() -> Io {
        Io {
            runner: crate::system_runner(),
            sysfs: Some(
                std::env::var_os("SPECTRA_SYSFS")
                    .map(PathBuf::from)
                    .unwrap_or_else(|| PathBuf::from("/sys")),
            ),
            setter: Some(logind::setter()),
        }
    }

    pub fn commands(runner: Runner) -> Io {
        Io {
            runner,
            sysfs: None,
            setter: None,
        }
    }
}

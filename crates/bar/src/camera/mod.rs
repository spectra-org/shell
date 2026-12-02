//! The privacy entry's camera chip: which apps have a camera open, looked
//! up while a bar has the `privacy` entry (049): after a video device is
//! opened or closed (at most every [`EVERY`]), or every [`EVERY`] when
//! inotify is not there. The `/proc` scan walks every process's fds, too
//! costly to run blindly every few seconds (146).

pub mod devices;
pub mod scan;

use std::path::Path;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::Camera;
use spectra_core::rt;
use spectra_core::rt::time::{Instant, sleep, sleep_until};

use crate::Config;

pub const EVERY: Duration = Duration::from_secs(2);
/// After an open or close, so a burst (an app probing its devices) scans once.
pub const SETTLE: Duration = Duration::from_millis(150);

/// A bar (the global one or a monitor's) lists the `privacy` entry.
pub fn wanted(cfg: &Config) -> bool {
    let has = |e: &[String]| e.iter().any(|e| e == "privacy");
    has(&cfg.entries)
        || cfg
            .monitors
            .iter()
            .any(|o| o.entries.as_deref().is_some_and(has))
}

/// Publishes `Camera` on every change; idle (the default part) unless
/// `wanted`.
pub async fn run(bus: Bus, cfg: Config) -> anyhow::Result<()> {
    let Some(uid) = wanted(&cfg).then(scan::own_uid).flatten() else {
        return std::future::pending().await;
    };
    let mut devices = match devices::Devices::new(Path::new("/dev")) {
        Ok(d) => Some(d),
        Err(e) => {
            eprintln!("bar: no inotify on /dev ({e}); the camera is looked up every 2 s");
            None
        }
    };
    let mut last: Option<Camera> = None;
    loop {
        let scanned = Instant::now();
        let apps = rt::spawn_blocking(move || scan::camera_apps(Path::new("/proc"), uid)).await?;
        let next = Camera {
            watching: true,
            apps,
        };
        if last.as_ref() != Some(&next) {
            bus.publish(Event::slice(next.clone()));
            last = Some(next);
        }
        match devices.as_mut() {
            Some(d) => match d.changed().await {
                Ok(()) => {
                    sleep_until((Instant::now() + SETTLE).max(scanned + EVERY)).await;
                    let _ = d.drain();
                }
                Err(e) => {
                    eprintln!(
                        "bar: inotify on /dev failed ({e}); the camera is looked up every 2 s"
                    );
                    devices = None;
                }
            },
            None => sleep(EVERY).await,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn cfg(t: &str) -> Config {
        toml::from_str(t).unwrap()
    }

    #[test]
    fn wanted_only_with_the_entry() {
        assert!(!wanted(&cfg("")));
        assert!(wanted(&cfg("entries = [\"clock\", \"privacy\"]")));
        assert!(wanted(&cfg(
            "[[monitors]]\nmatch = \"DP-1\"\nentries = [\"privacy\"]"
        )));
        assert!(!wanted(&cfg(
            "[[monitors]]\nmatch = \"DP-1\"\nenable = false"
        )));
    }
}

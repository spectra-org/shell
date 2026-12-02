//! Fast start: what the daemon's first state waits for, and a timing
//! probe. With `SPECTRA_STARTUP_DEBUG=1` the daemon logs how long after its
//! start each step happened ("startup: +12 ms serving"); off by default.

use std::collections::HashSet;
use std::sync::OnceLock;
use std::time::Instant;

use spectra_core::bus::Event;
use spectra_core::model::{BarInfo, WallpaperMap};
use spectra_core::slice::Part;

/// The first state goes out once the parts' defaults, the wallpaper and the
/// bar have been published (each at least once, even unchanged from the
/// default), so a shell showing its cached state never gets an empty one in
/// between.
#[derive(Default)]
pub struct FirstState {
    defaults: bool,
    wallpaper: bool,
    bar: bool,
}

impl FirstState {
    /// Notes `e`; true once both have been seen.
    pub fn see(&mut self, e: &Event) -> bool {
        match e {
            Event::Defaults(_) => self.defaults = true,
            Event::Slice(s) => {
                self.wallpaper |= s.key() == WallpaperMap::KEY;
                self.bar |= s.key() == BarInfo::KEY;
            }
            _ => {}
        }
        self.defaults && self.wallpaper && self.bar
    }
}

static START: OnceLock<Instant> = OnceLock::new();
static ON: OnceLock<bool> = OnceLock::new();

/// Call first thing in `main`: the clock everything is measured from.
pub fn begin() {
    START.get_or_init(Instant::now);
}

/// Whether the probe is on (`SPECTRA_STARTUP_DEBUG=1`).
pub fn on() -> bool {
    *ON.get_or_init(|| std::env::var_os("SPECTRA_STARTUP_DEBUG").is_some_and(|v| v == "1"))
}

/// Logs `label` with the time since `begin` (when the probe is on).
pub fn mark(label: &str) {
    if on() {
        let ms = START.get_or_init(Instant::now).elapsed().as_secs_f64() * 1000.0;
        eprintln!("startup: +{ms:.0} ms {label}");
    }
}

/// Logs the first state change of each event kind: its name only, never
/// its content.
pub fn first_event(seen: &mut HashSet<String>, e: &Event) {
    if !on() {
        return;
    }
    let name = match e {
        Event::Slice(s) => s.key().to_string(),
        _ => format!("{e:?}"),
    };
    let name = name.split(['(', ' ', '{']).next().unwrap_or_default();
    if seen.insert(name.to_string()) {
        mark(&format!("first {name}"));
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn first_state_needs_defaults_wallpaper_and_bar() {
        let mut f = FirstState::default();
        assert!(!f.see(&Event::ModesChanged(Vec::new())));
        assert!(!f.see(&Event::slice(BarInfo::default())));
        assert!(!f.see(&Event::slice(WallpaperMap::default())));
        assert!(f.see(&Event::Defaults(Vec::new())));
        let mut f = FirstState::default();
        assert!(!f.see(&Event::Defaults(Vec::new())));
        assert!(!f.see(&Event::slice(WallpaperMap::default())));
        assert!(f.see(&Event::slice(BarInfo::default())));
    }
}

//! `SPECTRA_THEME_DEBUG=1`: one "theme: … at <epoch ms>" line per step
//! (wallpaper event, seed, scheme, theme.json), so the daemon's timing lines
//! line up with the shell's (same variable, same clock).

use std::sync::OnceLock;
use std::time::{SystemTime, UNIX_EPOCH};

pub fn on() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| std::env::var_os("SPECTRA_THEME_DEBUG").is_some_and(|v| v == "1"))
}

pub fn epoch_ms() -> u128 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_millis())
}

/// Logs `what` with the wall clock, when debugging is on.
pub fn log(what: impl FnOnce() -> String) {
    if on() {
        eprintln!("theme: {} at {}", what(), epoch_ms());
    }
}

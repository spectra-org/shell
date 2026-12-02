//! `SPECTRA_DEBUG_WAKES=1`: logs every [`EVERY`] how often each source woke
//! the daemon (timers by call site, bus events by kind, client messages,
//! Hyprland events, child processes; 146). Off by default; off, each count
//! is one atomic load.

use std::time::Duration;

use spectra_core::rt;

pub const EVERY: Duration = Duration::from_secs(10);
/// Sources per line, the busiest first.
const SHOWN: usize = 12;

/// Starts the counters and their log when the env asks for them.
pub fn start() {
    if !wanted(std::env::var_os("SPECTRA_DEBUG_WAKES").as_deref()) {
        return;
    }
    rt::wakes::enable();
    eprintln!("debug: counting wakes, a line every {} s", EVERY.as_secs());
    rt::spawn(async {
        let mut last = rt::time::Instant::now();
        loop {
            rt::time::sleep(EVERY).await;
            let now = rt::time::Instant::now();
            let secs = (now - last).as_secs_f64().max(0.001);
            last = now;
            let line = rt::wakes::report(&rt::wakes::take(), secs, SHOWN);
            eprintln!("debug: {line}");
        }
    });
}

fn wanted(v: Option<&std::ffi::OsStr>) -> bool {
    v.is_some_and(|v| v == "1")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_one_turns_it_on() {
        assert!(wanted(Some("1".as_ref())));
        assert!(!wanted(Some("0".as_ref())));
        assert!(!wanted(Some("".as_ref())));
        assert!(!wanted(None));
    }
}

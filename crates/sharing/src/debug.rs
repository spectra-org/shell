//! `SPECTRA_SHARE_DEBUG=1`: one log line per screencast
//! event, stream count and published change, with milliseconds since the
//! daemon started. Targets only (monitor and workspace names, window
//! addresses); never window titles.

use std::sync::OnceLock;
use std::time::Instant;

fn start() -> Option<Instant> {
    static ON: OnceLock<Option<Instant>> = OnceLock::new();
    *ON.get_or_init(|| {
        (std::env::var("SPECTRA_SHARE_DEBUG").as_deref() == Ok("1")).then(Instant::now)
    })
}

pub fn log(msg: &str) {
    if let Some(t) = start() {
        eprintln!("share-debug: +{} ms {msg}", t.elapsed().as_millis());
    }
}

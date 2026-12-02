//! The last location and report, in the state dir. Metric, provider-neutral.

use std::path::Path;

use serde::{Deserialize, Serialize};
use spectra_core::fsutil::write_atomic;

use crate::model::{Location, Report};

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Cache {
    /// The location setting this was made for, see `Source::key`.
    pub key: String,
    pub location: Option<Location>,
    pub located_at: u64,
    pub report: Option<Report>,
    pub fetched_at: u64,
}

impl Cache {
    pub fn new(key: String) -> Self {
        Self {
            key,
            location: None,
            located_at: 0,
            report: None,
            fetched_at: 0,
        }
    }
}

/// `None` for a missing or unreadable file. Logs without the file's content
/// (parse errors can quote it).
pub fn load(path: &Path) -> Option<Cache> {
    let text = match std::fs::read_to_string(path) {
        Ok(t) => t,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return None,
        Err(e) => {
            eprintln!("weather: cannot read the cache ({}), ignoring it", e.kind());
            return None;
        }
    };
    match serde_json::from_str(&text) {
        Ok(c) => Some(c),
        Err(_) => {
            eprintln!("weather: the cache is damaged, ignoring it");
            None
        }
    }
}

/// A write error is logged and changes nothing else.
pub fn save(path: &Path, cache: &Cache) {
    let written = serde_json::to_string(cache)
        .map_err(|_| "serialize failed".to_string())
        .and_then(|s| write_atomic(path, &s).map_err(|e| e.kind().to_string()));
    if let Err(e) = written {
        eprintln!("weather: cannot save the cache ({e})");
    }
}

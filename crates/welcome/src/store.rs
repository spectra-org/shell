//! `$XDG_STATE_HOME/spectra/welcome.json`: whether the welcome was finished.

use std::path::Path;

use serde::{Deserialize, Serialize};

pub const FILE: &str = "welcome.json";
const VERSION: u32 = 1;

#[derive(Serialize, Deserialize, Debug, Clone, Default, PartialEq)]
#[serde(default)]
pub struct Stored {
    pub version: u32,
    /// Done or Skip all.
    pub done: bool,
    /// When (unix seconds).
    pub at: u64,
    /// The steps left unfinished.
    pub skipped: Vec<String>,
}

/// The file, or `None` when it is missing or unreadable (a broken file
/// counts as not done: the welcome shows again, nothing worse).
pub fn read(path: &Path) -> Option<Stored> {
    let s = std::fs::read_to_string(path).ok()?;
    serde_json::from_str(&s)
        .inspect_err(|e| eprintln!("welcome: {} unreadable: {e}", path.display()))
        .ok()
}

pub fn write_done(path: &Path, skipped: Vec<String>) -> anyhow::Result<Stored> {
    let at = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_secs());
    let s = Stored {
        version: VERSION,
        done: true,
        at,
        skipped,
    };
    if let Some(d) = path.parent() {
        std::fs::create_dir_all(d)?;
    }
    spectra_core::fsutil::write_atomic(path, &serde_json::to_string_pretty(&s)?)?;
    Ok(s)
}

pub fn forget(path: &Path) -> std::io::Result<()> {
    match std::fs::remove_file(path) {
        Err(e) if e.kind() != std::io::ErrorKind::NotFound => Err(e),
        _ => Ok(()),
    }
}

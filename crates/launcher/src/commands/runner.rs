//! Port and adapter for starting an app or a `run` row's command. Tests
//! use a fake; the daemon starts it in its own scope (`spectra_core::launch`).

use spectra_core::launch::Launch;

pub trait Runner: Send + Sync {
    fn run(&self, app: &Launch) -> std::io::Result<()>;
}

/// Starts it detached from the daemon's cgroup and reaps it in a thread.
pub struct SpawnRunner;

impl Runner for SpawnRunner {
    fn run(&self, app: &Launch) -> std::io::Result<()> {
        spectra_core::launch::start(app)
    }
}

/// A `run` row's scope name: its program's file name.
pub fn row_name(argv: &[String]) -> String {
    argv.first()
        .map(|p| p.rsplit('/').next().unwrap_or(p).to_string())
        .unwrap_or_default()
}

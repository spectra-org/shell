//! `spectra music|calendar|home …`: the app's own command (beside this
//! binary, else its SPECTRA_<APP>, else on PATH), with the same arguments.

use std::os::unix::process::CommandExt;
use std::path::PathBuf;

pub fn music() -> PathBuf {
    use spectra_music_core::{launch, paths};
    launch::service_binary(&paths::env, launch::own_dir().as_deref())
}

pub fn calendar() -> PathBuf {
    use spectra_calendar_core::{launch, paths};
    launch::service_binary(&paths::env, launch::own_dir().as_deref())
}

pub fn home() -> PathBuf {
    use spectra_home_core::{launch, paths};
    launch::service_binary(&paths::env, launch::own_dir().as_deref())
}

/// Replaces this process with `bin args`; returns only on failure.
pub fn exec(bin: PathBuf, args: Vec<String>) -> anyhow::Result<()> {
    let e = std::process::Command::new(&bin).args(args).exec();
    Err(anyhow::anyhow!("running {}: {e}", bin.display()))
}

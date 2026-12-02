//! The real picker process and the fallback.

use std::fs::{File, OpenOptions};
use std::os::unix::fs::{DirBuilderExt, OpenOptionsExt};
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::time::{Duration, Instant};

use crate::session::{Launcher, Picker};

/// Where the picker's QML lives: Spectra's shell dir.
pub const SPEC: spectra_qsapp::Spec = spectra_qsapp::Spec {
    name: "share picker",
    entry: "share-picker.qml",
    target: "sharepicker",
    shell_id: "spectra-share-picker",
    shell_dir_env: "SPECTRA_SHELL_DIR",
    beside: &["../share/spectra/shell", "../../shell"],
    fallback: "shell",
    service_env: "SPECTRA_SHARE_PICKER_BIN",
};

/// `qs -p <shell>/share-picker.qml`, its output in a log, the xdph lists in
/// its environment (inherited), dying with this process.
pub struct Qs {
    pub qs: PathBuf,
    pub entry: PathBuf,
    pub log: Option<PathBuf>,
    /// JSON for `SPECTRA_SHARE_PICKER` (restore start, refresh, section, timeout).
    pub settings: String,
}

struct Running(Child);

impl Picker for Running {
    fn running(&mut self) -> bool {
        matches!(self.0.try_wait(), Ok(None))
    }
    fn stop(&mut self) {
        let until = Instant::now() + Duration::from_secs(2);
        while Instant::now() < until {
            if !self.running() {
                return;
            }
            std::thread::sleep(Duration::from_millis(20));
        }
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

fn log_file(path: Option<&Path>) -> Option<File> {
    let p = path?;
    if let Some(d) = p.parent() {
        let _ = std::fs::create_dir_all(d);
    }
    OpenOptions::new()
        .create(true)
        .append(true)
        .mode(0o600)
        .open(p)
        .ok()
}

impl Launcher for Qs {
    fn launch(&self, socket: &Path) -> std::io::Result<Box<dyn Picker>> {
        let log = log_file(self.log.as_deref());
        let out = log
            .as_ref()
            .and_then(|f| f.try_clone().ok())
            .map_or_else(Stdio::null, Stdio::from);
        let err = log.map_or_else(Stdio::null, Stdio::from);
        let mut cmd = Command::new(&self.qs);
        cmd.arg("-p")
            .arg(&self.entry)
            .env("SPECTRA_SHARE_PICKER_SOCKET", socket)
            .env("SPECTRA_SHARE_PICKER", &self.settings)
            // Never xdph's pipe: xdph reads it to the end.
            .stdin(Stdio::null())
            .stdout(out)
            .stderr(err);
        // SAFETY: only an async-signal-safe prctl between fork and exec.
        unsafe {
            cmd.pre_exec(|| {
                rustix::process::set_parent_process_death_signal(Some(
                    rustix::process::Signal::TERM,
                ))
                .map_err(std::io::Error::from)
            });
        }
        Ok(Box::new(Running(cmd.spawn()?)))
    }
}

/// A private directory for the socket: `$XDG_RUNTIME_DIR/spectra-share-picker-<pid>`
/// (mode 0700), removed by [`Private`]'s drop.
pub struct Private(pub PathBuf);

impl Private {
    pub fn new() -> std::io::Result<Private> {
        let base = std::env::var_os("XDG_RUNTIME_DIR")
            .filter(|v| !v.is_empty())
            .map(PathBuf::from)
            .unwrap_or_else(std::env::temp_dir);
        let dir = base.join(format!("spectra-share-picker-{}", std::process::id()));
        // A leftover of an earlier run with the same pid.
        let _ = std::fs::remove_file(dir.join("s"));
        let _ = std::fs::remove_dir(&dir);
        std::fs::DirBuilder::new().mode(0o700).create(&dir)?;
        Ok(Private(dir))
    }
}

impl Drop for Private {
    fn drop(&mut self) {
        let _ = std::fs::remove_file(self.0.join("s"));
        let _ = std::fs::remove_dir(&self.0);
    }
}

/// `$XDG_STATE_HOME/spectra/share-picker.log`.
pub fn log_path() -> Option<PathBuf> {
    let base = match std::env::var_os("XDG_STATE_HOME") {
        Some(x) if !x.is_empty() => PathBuf::from(x),
        _ => PathBuf::from(std::env::var_os("HOME")?).join(".local/state"),
    };
    Some(base.join("spectra/share-picker.log"))
}

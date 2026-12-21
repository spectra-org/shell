//! `spectra shell`: the Quickshell child of the daemon process.
//! Pure parts (resolution order, crash window) are unit-tested; the rest
//! spawns and supervises `qs`.

pub mod env;

use std::ffi::OsString;
use std::path::{Path, PathBuf};
use std::process::Stdio;
use std::time::{Duration, Instant};

use anyhow::Context;
use spectra_core::rt::io::{AsyncBufReadExt, AsyncRead, BufReader, NextLine};
use spectra_core::rt::process::{Child, Command};
use spectra_core::rt::sync::oneshot;

pub const RESTART_DELAY: Duration = Duration::from_secs(1);
const MAX_CRASHES: usize = 5;
const CRASH_WINDOW: Duration = Duration::from_secs(60);
const STOP_GRACE: Duration = Duration::from_secs(3);

/// `--qs`, else `SPECTRA_QS` (the package wrapper sets it), else `qs` on PATH.
pub fn resolve_qs(flag: Option<PathBuf>, env: Option<OsString>) -> PathBuf {
    flag.or_else(|| env.filter(|v| !v.is_empty()).map(PathBuf::from))
        .unwrap_or_else(|| PathBuf::from("qs"))
}

/// `--shell-dir`, else `SPECTRA_SHELL_DIR`, else `<exe>/../share/spectra/shell`
/// (the package), else `./shell` (the repo). `exists` checks a directory.
pub fn resolve_shell_dir(
    flag: Option<PathBuf>,
    env: Option<OsString>,
    exe: Option<&Path>,
    exists: impl Fn(&Path) -> bool,
) -> PathBuf {
    if let Some(p) = flag {
        return p;
    }
    if let Some(p) = env.filter(|v| !v.is_empty()) {
        return PathBuf::from(p);
    }
    if let Some(p) = exe
        .and_then(|e| e.parent())
        .and_then(|bin| bin.parent())
        .map(|prefix| prefix.join("share/spectra/shell"))
        && exists(&p)
    {
        return p;
    }
    PathBuf::from("shell")
}

/// Crash bookkeeping: gives up at `MAX_CRASHES` crashes within `CRASH_WINDOW`.
#[derive(Default)]
pub struct CrashWindow {
    crashes: Vec<Instant>,
}

impl CrashWindow {
    /// Records a crash at `now`; true when the shell should not be restarted.
    pub fn record(&mut self, now: Instant) -> bool {
        self.crashes
            .retain(|t| now.saturating_duration_since(*t) < CRASH_WINDOW);
        self.crashes.push(now);
        self.crashes.len() >= MAX_CRASHES
    }
}

pub struct Spec {
    pub qs: PathBuf,
    pub shell_dir: PathBuf,
    /// The config file, for `[shell]` (read at every qs start).
    pub config: Option<PathBuf>,
}

impl Spec {
    fn command(&self) -> Command {
        use std::os::unix::process::CommandExt as _;
        let mut c = std::process::Command::new(&self.qs);
        c.arg("-p")
            .arg(self.shell_dir.join("shell.qml"))
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped());
        let renderer = env::renderer(self.config.as_deref());
        c.envs(env::qs_env(renderer, |k| std::env::var_os(k).is_some()));
        c.env(
            "QML_IMPORT_PATH",
            env::import_path(
                &self.shell_dir,
                std::env::var_os("QML_IMPORT_PATH").as_deref(),
            ),
        );
        // The shell dies with us even when we are killed hard (SIGKILL, a
        // crash), where kill_on_drop never runs.
        // SAFETY: only an async-signal-safe prctl between fork and exec.
        unsafe {
            c.pre_exec(|| {
                rustix::process::set_parent_process_death_signal(Some(
                    rustix::process::Signal::TERM,
                ))
                .map_err(Into::into)
            });
        }
        let mut c = Command::from(c);
        c.kill_on_drop(true);
        c
    }
}

fn pump<R: AsyncRead + Unpin + Send + 'static>(r: R, err: bool) {
    spectra_core::rt::spawn(async move {
        let mut lines = BufReader::new(r).lines();
        while let Ok(Some(l)) = lines.next_line().await {
            if err {
                eprintln!("shell: {l}");
            } else {
                println!("shell: {l}");
            }
        }
    });
}

async fn stop_child(child: &mut Child) {
    if let Some(pid) = rustix::process::Pid::from_raw(child.id() as i32) {
        let _ = rustix::process::kill_process(pid, rustix::process::Signal::TERM);
        if spectra_core::rt::time::timeout(STOP_GRACE, child.status())
            .await
            .is_ok()
        {
            return;
        }
    }
    let _ = child.kill();
    let _ = child.status().await;
}

/// Runs `qs`, restarting it after `RESTART_DELAY`. Returns Ok when `stop`
/// fires (child stopped), Err when it crashes too often.
pub async fn supervise(spec: Spec, mut stop: oneshot::Receiver<()>) -> anyhow::Result<()> {
    let mut window = CrashWindow::default();
    loop {
        let mut child = spec
            .command()
            .spawn()
            .with_context(|| format!("starting {}", spec.qs.display()))?;
        if let Some(o) = child.stdout.take() {
            pump(o, false);
        }
        if let Some(e) = child.stderr.take() {
            pump(e, true);
        }
        eprintln!("shell: started (pid {})", child.id());
        crate::startup::mark("qs spawned");
        spectra_core::select! {
            _ = &mut stop => {
                stop_child(&mut child).await;
                return Ok(());
            }
            status = child.status() => {
                eprintln!("shell: exited ({})", status.map_or_else(|e| e.to_string(), |s| s.to_string()));
            }
        }
        if window.record(Instant::now()) {
            anyhow::bail!(
                "the shell crashed {MAX_CRASHES} times within {} s; giving up",
                CRASH_WINDOW.as_secs()
            );
        }
        spectra_core::select! {
            _ = &mut stop => return Ok(()),
            _ = spectra_core::rt::time::sleep(RESTART_DELAY) => {}
        }
    }
}

/// `-d`: starts this same command in a new session with output appended to
/// `log`, then returns the child's pid.
pub fn detach(args: Vec<OsString>, log: &Path) -> anyhow::Result<u32> {
    use std::os::unix::process::CommandExt;
    if let Some(dir) = log.parent() {
        std::fs::create_dir_all(dir).with_context(|| format!("creating {}", dir.display()))?;
    }
    let out = std::fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(log)
        .with_context(|| format!("opening {}", log.display()))?;
    let mut cmd = std::process::Command::new(std::env::current_exe()?);
    cmd.args(args)
        .stdin(Stdio::null())
        .stdout(out.try_clone()?)
        .stderr(out);
    // SAFETY: setsid is async-signal-safe and touches no shared state.
    unsafe {
        cmd.pre_exec(|| rustix::process::setsid().map(|_| ()).map_err(Into::into));
    }
    Ok(cmd.spawn()?.id())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn os(s: &str) -> Option<OsString> {
        Some(s.into())
    }

    #[test]
    fn qs_order() {
        assert_eq!(resolve_qs(Some("/f".into()), os("/e")), PathBuf::from("/f"));
        assert_eq!(resolve_qs(None, os("/e")), PathBuf::from("/e"));
        assert_eq!(resolve_qs(None, os("")), PathBuf::from("qs"));
        assert_eq!(resolve_qs(None, None), PathBuf::from("qs"));
    }

    #[test]
    fn shell_dir_order() {
        let exe = Path::new("/nix/store/x/bin/spectra");
        let pkg = PathBuf::from("/nix/store/x/share/spectra/shell");
        let yes = |_: &Path| true;
        let no = |_: &Path| false;
        assert_eq!(
            resolve_shell_dir(Some("/f".into()), os("/e"), Some(exe), yes),
            PathBuf::from("/f")
        );
        assert_eq!(
            resolve_shell_dir(None, os("/e"), Some(exe), yes),
            PathBuf::from("/e")
        );
        assert_eq!(resolve_shell_dir(None, None, Some(exe), yes), pkg);
        assert_eq!(
            resolve_shell_dir(None, None, Some(exe), no),
            PathBuf::from("shell")
        );
        assert_eq!(
            resolve_shell_dir(None, None, None, yes),
            PathBuf::from("shell")
        );
    }

    #[test]
    fn crash_window_gives_up_on_fifth_within_a_minute() {
        let t0 = Instant::now();
        let mut w = CrashWindow::default();
        for i in 0..4 {
            assert!(!w.record(t0 + Duration::from_secs(i * 10)));
        }
        assert!(w.record(t0 + Duration::from_secs(40)));
    }

    #[test]
    fn old_crashes_expire() {
        let t0 = Instant::now();
        let mut w = CrashWindow::default();
        for i in 0..4 {
            assert!(!w.record(t0 + Duration::from_secs(i)));
        }
        // 70 s later the earlier four are outside the window.
        assert!(!w.record(t0 + Duration::from_secs(75)));
    }
}

//! xdph's own hyprland-share-picker, when Spectra's picker never came up:
//! same arguments and environment, its stdout passed on to xdph. It gets
//! the same time limit, so this process always ends.

use std::ffi::OsString;
use std::io::Read;
use std::os::unix::process::CommandExt;
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

/// `SPECTRA_SHARE_PICKER_FALLBACK` (the package sets xdph's), else
/// `hyprland-share-picker` on PATH.
pub fn binary() -> OsString {
    std::env::var_os("SPECTRA_SHARE_PICKER_FALLBACK")
        .filter(|v| !v.is_empty())
        .unwrap_or_else(|| "hyprland-share-picker".into())
}

/// Runs it; its stdout once it ended, `None` when it ran out of time (then
/// it is killed).
pub fn run(bin: &OsString, args: &[String], limit: Duration) -> std::io::Result<Option<Vec<u8>>> {
    let mut cmd = Command::new(bin);
    cmd.args(args).stdin(Stdio::null()).stdout(Stdio::piped());
    // SAFETY: only an async-signal-safe prctl between fork and exec.
    unsafe {
        cmd.pre_exec(|| {
            rustix::process::set_parent_process_death_signal(Some(rustix::process::Signal::TERM))
                .map_err(std::io::Error::from)
        });
    }
    let mut child = cmd.spawn()?;
    let mut out = child.stdout.take().expect("piped");
    let (tx, rx) = std::sync::mpsc::channel();
    std::thread::spawn(move || {
        let mut buf = Vec::new();
        let _ = out.read_to_end(&mut buf);
        let _ = tx.send(buf);
    });
    let until = Instant::now() + limit;
    loop {
        if child.try_wait()?.is_some() {
            break;
        }
        if Instant::now() >= until {
            let _ = child.kill();
            let _ = child.wait();
            return Ok(None);
        }
        std::thread::sleep(Duration::from_millis(50));
    }
    // A child of its own could keep the pipe open: not past the limit.
    let left = until
        .saturating_duration_since(Instant::now())
        .max(Duration::from_millis(200));
    Ok(rx.recv_timeout(left).ok())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sh(script: &str, limit_ms: u64) -> Option<Vec<u8>> {
        let args = vec!["-c".to_string(), script.to_string()];
        run(&"sh".into(), &args, Duration::from_millis(limit_ms)).unwrap()
    }

    #[test]
    fn passes_its_answer_on() {
        assert_eq!(
            sh("echo '[SELECTION]/screen:DP-1'", 5000).as_deref(),
            Some(&b"[SELECTION]/screen:DP-1\n"[..])
        );
    }

    #[test]
    fn a_hanging_one_is_killed_in_time() {
        let start = Instant::now();
        assert_eq!(sh("sleep 30", 300), None);
        assert!(start.elapsed() < Duration::from_secs(5));
    }

    #[test]
    fn a_missing_one_is_an_error() {
        assert!(run(&"/nonexistent/picker".into(), &[], Duration::from_secs(1)).is_err());
    }
}

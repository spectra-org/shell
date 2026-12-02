//! `run`: a program started directly (no shell, stdin closed), in its own
//! process group, killed with it at the timeout; output to the log, cut.

use std::io::Read;
use std::os::unix::process::CommandExt;
use std::process::Stdio;
use std::time::{Duration, Instant};

use crate::model::Command;

/// Output kept per stream for the log.
const CUT: usize = 4096;

/// Runs `cmd` to its end on a blocking thread; `Err` on a spawn failure,
/// a timeout or a non-zero exit.
pub async fn run(cmd: Command, env: Vec<(String, String)>, rule: String) -> Result<(), String> {
    spectra_core::rt::spawn_blocking(move || run_blocking(&cmd, &env, &rule))
        .await
        .map_err(|e| format!("run: {e}"))?
}

fn drain(r: Option<impl Read + Send + 'static>) -> Option<std::thread::JoinHandle<String>> {
    let mut r = r?;
    Some(std::thread::spawn(move || {
        let mut kept = Vec::new();
        let mut buf = [0u8; 4096];
        while let Ok(n) = r.read(&mut buf) {
            if n == 0 {
                break;
            }
            let room = CUT.saturating_sub(kept.len());
            kept.extend_from_slice(&buf[..n.min(room)]);
        }
        String::from_utf8_lossy(&kept).trim_end().to_string()
    }))
}

fn run_blocking(cmd: &Command, env: &[(String, String)], rule: &str) -> Result<(), String> {
    let mut c = std::process::Command::new(&cmd.program);
    c.args(&cmd.args)
        .envs(&cmd.env)
        .envs(env.iter().map(|(k, v)| (k, v)))
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .process_group(0);
    if let Some(d) = &cmd.cwd {
        c.current_dir(d);
    }
    let mut child = c.spawn().map_err(|e| format!("{}: {e}", cmd.program))?;
    let out = drain(child.stdout.take());
    let err = drain(child.stderr.take());
    let deadline = Instant::now() + Duration::from_millis(cmd.timeout_ms.into());
    let status = loop {
        match child.try_wait() {
            Ok(Some(s)) => break Some(s),
            Ok(None) if Instant::now() >= deadline => break None,
            Ok(None) => std::thread::sleep(Duration::from_millis(20)),
            Err(e) => return Err(format!("{}: {e}", cmd.program)),
        }
    };
    if status.is_none() {
        if let Some(pid) = rustix::process::Pid::from_raw(child.id() as i32) {
            let _ = rustix::process::kill_process_group(pid, rustix::process::Signal::KILL);
        }
        let _ = child.wait();
    }
    let join = |h: Option<std::thread::JoinHandle<String>>| {
        h.and_then(|h| h.join().ok()).unwrap_or_default()
    };
    let (out, err) = (join(out), join(err));
    for (what, text) in [("out", &out), ("err", &err)] {
        if !text.is_empty() {
            eprintln!("rules: {rule}: {} std{what}: {text}", cmd.program);
        }
    }
    match status {
        None => Err(format!(
            "{} timed out after {} ms",
            cmd.program, cmd.timeout_ms
        )),
        Some(s) if s.success() => Ok(()),
        Some(s) => Err(format!(
            "{} exited with {s}{}",
            cmd.program,
            err.lines()
                .last()
                .map(|l| format!(": {l}"))
                .unwrap_or_default()
        )),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn cmd(program: &str, args: &[&str], timeout_ms: u32) -> Command {
        Command {
            program: program.into(),
            args: args.iter().map(|s| s.to_string()).collect(),
            env: [("A".to_string(), "1".to_string())].into(),
            cwd: None,
            timeout_ms,
            wait: true,
        }
    }

    #[test]
    fn runs_without_a_shell_and_reports_failures() {
        let env = vec![("SPECTRA_RULE".to_string(), "r".to_string())];
        assert!(run_blocking(&cmd("true", &[], 5000), &env, "r").is_ok());
        let e = run_blocking(&cmd("sh", &["-c", "echo no >&2; exit 3"], 5000), &env, "r");
        assert!(e.unwrap_err().contains("exit status: 3: no"));
        // Arguments are passed as they are: no shell expands them.
        let ok = run_blocking(
            &cmd(
                "sh",
                &[
                    "-c",
                    "test \"$1\" = '$A;x' && test \"$A$SPECTRA_RULE\" = 1r",
                    "-",
                    "$A;x",
                ],
                5000,
            ),
            &env,
            "r",
        );
        assert!(ok.is_ok(), "{ok:?}");
        assert!(run_blocking(&cmd("/no/such/program", &[], 5000), &env, "r").is_err());
    }

    #[test]
    fn a_timeout_kills_the_process_group() {
        let t = Instant::now();
        let e = run_blocking(&cmd("sh", &["-c", "sleep 30 & sleep 30"], 200), &[], "r");
        assert!(e.unwrap_err().contains("timed out"));
        assert!(
            t.elapsed() < Duration::from_secs(5),
            "the pipes closed: the group died"
        );
    }
}

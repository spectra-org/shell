//! The external programs capture runs, behind a trait so tests never start one.

use std::io;
use std::path::PathBuf;
use std::process::Stdio;
use std::sync::Arc;
use std::time::Duration;

pub use spectra_core::rt::BoxFuture;

pub trait Tools: Send + Sync {
    /// Runs an argv (never a shell) and returns its stdout; non-zero is an error.
    fn run(&self, argv: Vec<String>) -> BoxFuture<'static, io::Result<String>>;
    /// Runs an argv with `file` as stdin.
    fn run_stdin(&self, argv: Vec<String>, file: PathBuf) -> BoxFuture<'static, io::Result<()>>;
    /// Runs an argv with extra environment until it exits. Dropping the
    /// future does not kill it.
    fn spawn_wait(
        &self,
        argv: Vec<String>,
        env: Vec<(String, String)>,
    ) -> BoxFuture<'static, io::Result<()>>;
    /// Runs an app (`name` names it) until it exits, in its own systemd
    /// scope when there is one (`spectra_core::launch`), so it outlives a
    /// restart of the daemon.
    fn spawn_app(&self, name: &str, argv: Vec<String>) -> BoxFuture<'static, io::Result<()>>;
}

fn command(argv: &[String]) -> io::Result<spectra_core::rt::process::Command> {
    let (prog, args) = argv
        .split_first()
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "empty argv"))?;
    let mut c = spectra_core::rt::process::Command::new(prog);
    c.args(args);
    Ok(c)
}

fn failed(prog: &str, status: std::process::ExitStatus, stderr: &[u8]) -> io::Error {
    io::Error::other(format!(
        "{prog} exited with {status}: {}",
        String::from_utf8_lossy(stderr).trim()
    ))
}

struct System;

impl Tools for System {
    fn run(&self, argv: Vec<String>) -> BoxFuture<'static, io::Result<String>> {
        Box::pin(async move {
            let out = command(&argv)?
                .stdin(Stdio::null())
                .kill_on_drop(true)
                .output()
                .await?;
            if !out.status.success() {
                return Err(failed(&argv[0], out.status, &out.stderr));
            }
            Ok(String::from_utf8_lossy(&out.stdout).into_owned())
        })
    }

    fn run_stdin(&self, argv: Vec<String>, file: PathBuf) -> BoxFuture<'static, io::Result<()>> {
        Box::pin(async move {
            // No pipes: wl-copy forks into the background and would keep a
            // piped stderr open, so waiting for its EOF never ends. stderr goes
            // to the daemon log.
            let status = command(&argv)?
                .stdin(Stdio::from(std::fs::File::open(&file)?))
                .stdout(Stdio::null())
                .kill_on_drop(true)
                .status()
                .await?;
            if !status.success() {
                return Err(io::Error::other(format!(
                    "{} exited with {status}",
                    argv[0]
                )));
            }
            Ok(())
        })
    }

    fn spawn_wait(
        &self,
        argv: Vec<String>,
        env: Vec<(String, String)>,
    ) -> BoxFuture<'static, io::Result<()>> {
        Box::pin(async move {
            let status = command(&argv)?
                .envs(env)
                .stdin(Stdio::null())
                .stdout(Stdio::null())
                .kill_on_drop(false)
                .status()
                .await?;
            if !status.success() {
                return Err(io::Error::other(format!(
                    "{} exited with {status}",
                    argv[0]
                )));
            }
            Ok(())
        })
    }

    fn spawn_app(&self, name: &str, argv: Vec<String>) -> BoxFuture<'static, io::Result<()>> {
        let l = spectra_core::launch::Launch {
            name: name.to_string(),
            argv,
            ..Default::default()
        };
        Box::pin(async move {
            let prog = l.argv.first().cloned().unwrap_or_default();
            let status = spectra_core::rt::spawn_blocking(move || spectra_core::launch::run(&l))
                .await
                .map_err(io::Error::other)??;
            if !status.success() {
                return Err(io::Error::other(format!("{prog} exited with {status}")));
            }
            Ok(())
        })
    }
}

pub fn system_tools() -> Arc<dyn Tools> {
    Arc::new(System)
}

/// How long a notification may wait for a click.
const NOTIFICATION_WAIT: Duration = Duration::from_secs(600);

/// `notify-send -a spectra <args>`; its stdout (the chosen action, or the id with
/// `-p`), or None after logging as `module`. A popup that never closes is
/// dropped, and its notify-send with it, after `NOTIFICATION_WAIT`.
pub(crate) async fn notify(tools: &dyn Tools, module: &str, args: Vec<String>) -> Option<String> {
    let mut argv = vec!["notify-send".to_string(), "-a".into(), "spectra".into()];
    argv.extend(args);
    match spectra_core::rt::time::timeout(NOTIFICATION_WAIT, tools.run(argv)).await {
        Ok(Ok(out)) => Some(out.trim().to_string()),
        Ok(Err(e)) => {
            eprintln!("{module}: notification failed: {e}");
            None
        }
        Err(_) => {
            eprintln!("{module}: notification wait timed out");
            None
        }
    }
}

//! Starting a user-facing app outside the daemon's cgroup: in its own
//! transient systemd scope under `app.slice`, named
//! `app-spectra-<id>-<random>.scope` (the XDG scheme other launchers use).
//! Otherwise a restart of spectra.service (KillMode=control-group) kills
//! every app started from Spectra, and the apps count as its memory.
//! Without a systemd user manager (or `systemd-run`), or when systemd-run
//! fails before the app runs, the app is started directly, in its own
//! process group. Helpers Spectra waits on (an editor whose file it cleans
//! up, rule commands) are not apps: they stay. The shell's QML does the
//! same in `AppScope.qml`; keep the two alike.

use std::collections::BTreeMap;
use std::ffi::OsStr;
use std::fmt::Write as _;
use std::os::unix::fs::PermissionsExt;
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitStatus, Stdio};

/// One app to start.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Launch {
    /// Names the scope: the desktop entry id, or what the command is.
    pub name: String,
    pub argv: Vec<String>,
    /// None: the daemon's.
    pub cwd: Option<PathBuf>,
    /// Set (Some) or unset (None) on top of the daemon's environment.
    pub env: BTreeMap<String, Option<String>>,
}

/// The scope's unit name. The id is escaped like `systemd-escape`, `-`
/// included (it separates the scheme's fields); a trailing `.desktop` goes.
pub fn unit_name(name: &str, random: u32) -> String {
    let id = name.strip_suffix(".desktop").unwrap_or(name);
    let id = if id.is_empty() { "app" } else { id };
    let mut esc = String::new();
    for b in id.bytes() {
        // "app-spectra-" + id + "-xxxxxxxx.scope" stays within 255 bytes.
        if esc.len() > 200 {
            break;
        }
        if b.is_ascii_alphanumeric() || b == b':' || b == b'_' || b == b'.' {
            esc.push(b as char);
        } else {
            let _ = write!(esc, "\\x{b:02x}");
        }
    }
    format!("app-spectra-{esc}-{random:08x}.scope")
}

/// `argv` run by `systemd-run` in the scope `unit`. `--scope` makes the
/// scope, then execs in place (same pid, environment and cwd): a small
/// `sh` that deletes `marker` and execs the app. A marker still there
/// after systemd-run ended means the app never ran.
pub fn scoped_argv(unit: &str, marker: &Path, argv: &[String]) -> Vec<String> {
    let mut out: Vec<String> = [
        "systemd-run",
        "--user",
        "--scope",
        "--slice=app.slice",
        &format!("--unit={unit}"),
        "--collect",
        "--quiet",
        "--",
        "sh",
        "-c",
        "rm -f \"$0\"; exec \"$@\"",
        &marker.to_string_lossy(),
    ]
    .iter()
    .map(|s| s.to_string())
    .collect();
    out.extend(argv.iter().cloned());
    out
}

/// Whether a scope can be made: `systemd-run` on `path` and a user
/// manager (its private socket in `runtime_dir`).
pub fn probe(path: Option<&OsStr>, runtime_dir: Option<&Path>) -> bool {
    let manager = runtime_dir.is_some_and(|d| d.join("systemd/private").exists());
    let run = path.is_some_and(|p| {
        std::env::split_paths(p).any(|d| {
            std::fs::metadata(d.join("systemd-run"))
                .is_ok_and(|m| m.is_file() && m.permissions().mode() & 0o111 != 0)
        })
    });
    manager && run
}

fn random() -> u32 {
    use std::hash::{BuildHasher, Hasher};
    let mut h = std::collections::hash_map::RandomState::new().build_hasher();
    h.write_u128(
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0),
    );
    h.finish() as u32
}

/// The command for `argv` with `l`'s cwd and environment: no stdin or
/// stdout (its stderr goes to the daemon log), its own process group (a
/// signal to the daemon's group does not reach it).
fn command(l: &Launch, argv: &[String]) -> Command {
    let mut c = Command::new(&argv[0]);
    c.args(&argv[1..])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::inherit())
        .process_group(0);
    for (k, v) in &l.env {
        match v {
            Some(v) => c.env(k, v),
            None => c.env_remove(k),
        };
    }
    if let Some(d) = &l.cwd {
        c.current_dir(d);
    }
    c
}

/// Runs `l` until it exits: in a scope when `scope` names the marker's
/// directory and the scope's random part, else (or when systemd-run fails
/// before the app runs) directly.
pub fn run_with(l: &Launch, scope: Option<(&Path, u32)>) -> std::io::Result<ExitStatus> {
    if l.argv.is_empty() {
        return Err(std::io::Error::other("empty command"));
    }
    if let Some((dir, random)) = scope {
        let unit = unit_name(&l.name, random);
        let marker = dir.join(format!(".spectra-launch-{random:08x}"));
        let made = std::fs::OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(&marker);
        if made.is_ok() {
            let status = command(l, &scoped_argv(&unit, &marker, &l.argv))
                .spawn()
                .and_then(|mut c| c.wait());
            if !marker.exists() {
                return status;
            }
            let _ = std::fs::remove_file(&marker);
            let why = match status {
                Ok(s) => s.to_string(),
                Err(e) => e.to_string(),
            };
            eprintln!("launch: systemd-run failed for {unit} ({why}); starting it directly");
        }
    }
    command(l, &l.argv).spawn()?.wait()
}

/// `run_with` a scope when systemd is there (markers in the runtime dir).
pub fn run(l: &Launch) -> std::io::Result<ExitStatus> {
    let rt = std::env::var_os("XDG_RUNTIME_DIR").map(PathBuf::from);
    let systemd = probe(std::env::var_os("PATH").as_deref(), rt.as_deref());
    match rt.filter(|_| systemd) {
        Some(dir) => run_with(l, Some((&dir, random()))),
        None => run_with(l, None),
    }
}

/// Starts `l` in a thread that waits for it (no zombie); does not wait.
pub fn start(l: &Launch) -> std::io::Result<()> {
    if l.argv.is_empty() {
        return Err(std::io::Error::other("empty command"));
    }
    let l = l.clone();
    std::thread::spawn(move || {
        if let Err(e) = run(&l) {
            eprintln!("launch: could not start {}: {e}", l.argv[0]);
        }
    });
    Ok(())
}

#[cfg(test)]
mod tests;

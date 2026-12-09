//! Starting a user-facing app outside the daemon's cgroup: in its own
//! transient systemd scope under `app.slice`, named
//! `app-spectra-<id>-<random>.scope` (the XDG scheme other launchers use).
//! Otherwise a restart of spectra.service (KillMode=control-group) kills
//! every app started from Spectra, and the apps count as its memory.
//! Without a systemd user manager (or `systemd-run`) the app is started
//! directly, in its own process group. Helpers Spectra waits on (an
//! editor whose file it cleans up, rule commands) are not apps: they stay.

use std::collections::BTreeMap;
use std::ffi::OsStr;
use std::fmt::Write as _;
use std::os::unix::fs::PermissionsExt;
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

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
/// scope, then execs the argv in place: same pid, environment and cwd.
pub fn scoped_argv(unit: &str, argv: &[String]) -> Vec<String> {
    let mut out: Vec<String> = [
        "systemd-run",
        "--user",
        "--scope",
        "--slice=app.slice",
        &format!("--unit={unit}"),
        "--collect",
        "--quiet",
        "--",
    ]
    .iter()
    .map(|s| s.to_string())
    .collect();
    out.extend(argv.iter().cloned());
    out
}

/// What runs: the scoped argv when `systemd` (see `probe`), else `argv`.
pub fn final_argv(name: &str, argv: &[String], systemd: bool, random: u32) -> Vec<String> {
    if systemd {
        scoped_argv(&unit_name(name, random), argv)
    } else {
        argv.to_vec()
    }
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

/// `probe` on this process's environment.
pub fn systemd_available() -> bool {
    let rt = std::env::var_os("XDG_RUNTIME_DIR").map(PathBuf::from);
    probe(std::env::var_os("PATH").as_deref(), rt.as_deref())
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

/// `argv` as an app named `name` (scoped when systemd is there), for a
/// caller that spawns it itself.
pub fn app_argv(name: &str, argv: &[String]) -> Vec<String> {
    final_argv(name, argv, systemd_available(), random())
}

/// The command for `l`: no stdin or stdout (its stderr goes to the
/// daemon log), its own process group (a signal to the daemon's group
/// does not reach it).
pub fn command(l: &Launch, systemd: bool, random: u32) -> std::io::Result<Command> {
    if l.argv.is_empty() {
        return Err(std::io::Error::other("empty command"));
    }
    let argv = final_argv(&l.name, &l.argv, systemd, random);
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
    Ok(c)
}

/// Starts `l` and reaps it in a thread (no zombie); does not wait.
pub fn start(l: &Launch) -> std::io::Result<()> {
    let mut child = command(l, systemd_available(), random())?.spawn()?;
    std::thread::spawn(move || {
        let _ = child.wait();
    });
    Ok(())
}

#[cfg(test)]
mod tests;

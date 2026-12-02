//! gpu-screen-recorder: the only place that knows its argv and process name.

use std::ffi::{OsStr, OsString};
use std::io;
use std::os::unix::ffi::OsStrExt;
use std::os::unix::process::ExitStatusExt;
use std::path::Path;
use std::process::{ExitStatus, Stdio};
use std::time::Duration;

use rustix::process::{Pid, Signal, kill_process};

use crate::recorder::{Exit, RecordJob, Recorder, Recording, ReplayJob, Target};
use crate::tools::BoxFuture;

pub(crate) const NAME: &str = "gpu-screen-recorder";

/// How often an adopted recorder, which isn't our child, is looked for.
const POLL: Duration = Duration::from_millis(500);

pub(crate) struct Gsr {
    program: OsString,
}

impl Gsr {
    pub(crate) fn new() -> Self {
        Self {
            program: NAME.into(),
        }
    }

    /// Runs `program` instead; its base name stands in for the process name.
    #[cfg(test)]
    pub(crate) fn with_program(program: &Path) -> Self {
        Self {
            program: program.into(),
        }
    }
}

fn args(job: &RecordJob) -> Vec<OsString> {
    let mut a: Vec<OsString> = match &job.target {
        Target::Monitor { name, fps } => {
            vec![
                "-w".into(),
                name.into(),
                "-f".into(),
                fps.to_string().into(),
            ]
        }
        Target::Region { geometry, fps } => vec![
            "-w".into(),
            "region".into(),
            "-region".into(),
            geometry.into(),
            "-f".into(),
            fps.to_string().into(),
        ],
    };
    if job.sound {
        a.extend(["-a".into(), "default_output".into()]);
    }
    // Otherwise it prints its FPS to the daemon log every second.
    a.extend(["-v".into(), "no".into()]);
    a.extend(job.extra_args.iter().map(OsString::from));
    a.extend(["-o".into(), job.output.clone().into()]);
    a
}

/// The name the kernel shows for `program`: its base name, cut to 15 bytes.
/// Without the capability, gpu-screen-recorder asks for root through
/// pkexec, and pkexec refuses a `SHELL` not listed in /etc/shells (the
/// Nix dev shell's bash, say). Returns a listed shell to use instead, or
/// `None` to keep `current`. Prefers /bin/sh, else the first listed one.
fn listed_shell(current: Option<&OsStr>, shells: &str) -> Option<OsString> {
    let listed: Vec<&str> = shells
        .lines()
        .map(str::trim)
        .filter(|l| l.starts_with('/'))
        .collect();
    if listed.is_empty() || current.is_some_and(|c| listed.iter().any(|l| OsStr::new(l) == c)) {
        return None;
    }
    let pick = listed
        .iter()
        .find(|l| **l == "/bin/sh")
        .unwrap_or(&listed[0]);
    Some(OsString::from(pick))
}

fn comm_of(program: &OsStr) -> Vec<u8> {
    let base = Path::new(program).file_name().unwrap_or(program).as_bytes();
    base[..base.len().min(15)].to_vec()
}

/// Whether `pid` is running (not a zombie) under the name `comm`.
fn running(pid: u32, comm: &[u8]) -> bool {
    let Ok(stat) = std::fs::read(format!("/proc/{pid}/stat")) else {
        return false;
    };
    // `pid (comm) state ...`; comm may itself hold spaces and parentheses.
    let (Some(open), Some(close)) = (
        stat.iter().position(|&b| b == b'('),
        stat.iter().rposition(|&b| b == b')'),
    ) else {
        return false;
    };
    open < close
        && &stat[open + 1..close] == comm
        && !matches!(stat.get(close + 2), None | Some(b'Z' | b'X'))
}

/// Signals exactly one process. A pid that doesn't fit a positive `pid_t` is
/// refused: 0 and negatives would mean whole process groups.
fn signal(pid: u32, sig: Signal) -> io::Result<()> {
    let pid = i32::try_from(pid)
        .ok()
        .filter(|p| *p > 0)
        .and_then(Pid::from_raw)
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "bad pid"))?;
    Ok(kill_process(pid, sig)?)
}

impl Recorder for Gsr {
    fn name(&self) -> &'static str {
        NAME
    }

    fn start(&self, job: RecordJob) -> io::Result<Box<dyn Recording>> {
        // No kill on drop: it outlives the daemon, which finds it again
        // through the state file.
        self.spawn(args(&job), false)
    }

    fn start_replay(&self, job: ReplayJob) -> io::Result<Box<dyn Recording>> {
        // Killed with the module (a config reload, the daemon stopping):
        // nothing in it is kept unless saved.
        self.spawn(replay_args(&job), true)
    }

    fn adopt(&self, pid: u32) -> Option<Box<dyn Recording>> {
        let comm = comm_of(&self.program);
        (i32::try_from(pid).is_ok_and(|p| p > 0) && running(pid, &comm))
            .then(|| Box::new(Adopted { pid, comm }) as Box<dyn Recording>)
    }
}

impl Gsr {
    /// Own process group, so a terminal's Ctrl+C never reaches it.
    fn spawn(&self, argv: Vec<OsString>, kill_on_drop: bool) -> io::Result<Box<dyn Recording>> {
        let mut cmd = std::process::Command::new(&self.program);
        let shells = std::fs::read_to_string("/etc/shells").unwrap_or_default();
        if let Some(sh) = listed_shell(std::env::var_os("SHELL").as_deref(), &shells) {
            cmd.env("SHELL", sh);
        }
        use std::os::unix::process::CommandExt as _;
        cmd.args(argv)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::inherit())
            .process_group(0);
        let child = spectra_core::rt::process::Command::from(cmd)
            .kill_on_drop(kill_on_drop)
            .spawn()?;
        let pid = child.id();
        Ok(Box::new(Spawned { child, pid }))
    }
}

/// The replay buffer: `-r` seconds kept, `-c` container (needed when
/// `-o` is a directory); SIGUSR1 saves, SIGINT ends it without saving.
fn replay_args(job: &ReplayJob) -> Vec<OsString> {
    let mut a: Vec<OsString> = vec![
        "-w".into(),
        job.monitor.clone().into(),
        "-f".into(),
        job.fps.to_string().into(),
        "-r".into(),
        job.length_s.to_string().into(),
        "-c".into(),
        "mp4".into(),
    ];
    if job.sound {
        a.extend(["-a".into(), "default_output".into()]);
    }
    a.extend(["-v".into(), "no".into()]);
    a.extend(["-o".into(), job.dir.clone().into()]);
    a
}

/// A recorder this daemon started.
struct Spawned {
    child: spectra_core::rt::process::Child,
    pid: u32,
}

impl Spawned {
    /// Not once it has exited (reaped), so a reused pid is never signalled.
    fn send(&mut self, sig: Signal) -> io::Result<()> {
        match self.child.try_status() {
            Ok(None) => signal(self.pid, sig),
            _ => Ok(()),
        }
    }
}

fn exit_of(status: ExitStatus) -> Exit {
    let detail = match (status.code(), status.signal()) {
        (Some(c), _) => format!("status {c}"),
        (None, Some(s)) => format!("signal {s}"),
        (None, None) => "unknown status".to_string(),
    };
    Exit {
        success: status.success(),
        detail,
    }
}

impl Recording for Spawned {
    fn pid(&self) -> u32 {
        self.pid
    }

    fn stop(&mut self) -> io::Result<()> {
        self.send(Signal::INT)
    }

    fn pause(&mut self) -> io::Result<()> {
        self.send(Signal::USR2)
    }

    fn kill(&mut self) -> io::Result<()> {
        self.send(Signal::KILL)
    }

    fn save(&mut self) -> io::Result<()> {
        self.send(Signal::USR1)
    }

    fn wait(&mut self) -> BoxFuture<'_, Exit> {
        Box::pin(async move {
            match self.child.status().await {
                Ok(status) => exit_of(status),
                Err(e) => Exit {
                    success: false,
                    detail: e.to_string(),
                },
            }
        })
    }
}

/// A recorder an earlier daemon started. Its exit status is out of reach.
struct Adopted {
    pid: u32,
    comm: Vec<u8>,
}

impl Adopted {
    /// Checks first: the pid may have gone to another process since.
    fn send(&self, sig: Signal) -> io::Result<()> {
        if running(self.pid, &self.comm) {
            signal(self.pid, sig)
        } else {
            Ok(())
        }
    }
}

impl Recording for Adopted {
    fn pid(&self) -> u32 {
        self.pid
    }

    fn stop(&mut self) -> io::Result<()> {
        self.send(Signal::INT)
    }

    fn pause(&mut self) -> io::Result<()> {
        self.send(Signal::USR2)
    }

    fn kill(&mut self) -> io::Result<()> {
        self.send(Signal::KILL)
    }

    fn wait(&mut self) -> BoxFuture<'_, Exit> {
        Box::pin(async move {
            while running(self.pid, &self.comm) {
                spectra_core::rt::time::sleep(POLL).await;
            }
            Exit {
                success: false,
                detail: "unknown status".into(),
            }
        })
    }
}

#[cfg(test)]
mod tests {
    use std::os::unix::fs::PermissionsExt;
    use std::path::{Path, PathBuf};
    use std::time::Duration;

    use super::*;

    /// An executable `sh` script named like the recorder, so `comm` matches.
    fn stand_in(dir: &Path, body: &str) -> PathBuf {
        let p = dir.join(NAME);
        std::fs::write(&p, format!("#!/bin/sh\n{body}\n")).unwrap();
        std::fs::set_permissions(&p, std::fs::Permissions::from_mode(0o755)).unwrap();
        p
    }

    fn job(target: Target, sound: bool, extra: &[&str], dir: &Path) -> RecordJob {
        RecordJob {
            target,
            sound,
            extra_args: extra.iter().map(|s| s.to_string()).collect(),
            output: dir.join("out.mp4"),
        }
    }

    /// Starting right after writing the script can hit ETXTBSY if another
    /// test's fork still holds the write descriptor.
    fn start(g: &Gsr, j: RecordJob) -> Box<dyn Recording> {
        for _ in 0..200 {
            match g.start(j.clone()) {
                Err(e) if e.kind() == io::ErrorKind::ExecutableFileBusy => {
                    std::thread::sleep(Duration::from_millis(5));
                }
                r => return r.unwrap(),
            }
        }
        panic!("script stayed busy");
    }

    /// Kills what a test spawned, by pid, unless the test saw it exit.
    struct Reap(Option<u32>);

    impl Drop for Reap {
        fn drop(&mut self) {
            if let Some(pid) = self.0.and_then(|p| Pid::from_raw(p as i32)) {
                let _ = kill_process(pid, Signal::KILL);
            }
        }
    }

    async fn file_says(p: &Path, what: &str) {
        for _ in 0..1000 {
            if std::fs::read_to_string(p).is_ok_and(|s| s.contains(what)) {
                return;
            }
            spectra_core::rt::time::sleep(Duration::from_millis(5)).await;
        }
        panic!("{} never said {what}", p.display());
    }

    /// A stand-in that writes its args one per line, then exits.
    const PRINT_ARGS: &str = r#"for a in "$@"; do echo "$a"; done > "${0%/*}/args""#;

    async fn args_of(j: impl FnOnce(&Path) -> RecordJob) -> Vec<String> {
        let d = tempfile::tempdir().unwrap();
        let g = Gsr::with_program(&stand_in(d.path(), PRINT_ARGS));
        let mut r = start(&g, j(d.path()));
        let mut reap = Reap(Some(r.pid()));
        let exit = spectra_core::rt::time::timeout(Duration::from_secs(10), r.wait())
            .await
            .unwrap();
        reap.0 = None;
        assert!(exit.success, "{exit:?}");
        let s = std::fs::read_to_string(d.path().join("args")).unwrap();
        let out = d.path().join("out.mp4");
        s.lines()
            .map(|l| {
                if Path::new(l) == out {
                    "<temp>".to_string()
                } else {
                    l.to_string()
                }
            })
            .collect()
    }

    #[test]
    fn replay_argv() {
        let a = replay_args(&ReplayJob {
            monitor: "DP-1".into(),
            fps: 60,
            length_s: 30,
            sound: true,
            dir: "/home/u/Videos/Clips".into(),
        });
        let a: Vec<String> = a.iter().map(|s| s.to_string_lossy().into()).collect();
        assert_eq!(
            a.join(" "),
            "-w DP-1 -f 60 -r 30 -c mp4 -a default_output -v no -o /home/u/Videos/Clips"
        );
    }

    #[test]
    fn shell_kept_when_listed_else_replaced() {
        let shells = "# comment\n/run/current-system/sw/bin/fish\n/run/current-system/sw/bin/bash\n/bin/sh\n";
        let bash = OsStr::new("/run/current-system/sw/bin/bash");
        assert_eq!(listed_shell(Some(bash), shells), None);
        let dev = OsStr::new("/nix/store/x-bash-5.3/bin/bash");
        assert_eq!(listed_shell(Some(dev), shells), Some("/bin/sh".into()));
        assert_eq!(listed_shell(None, shells), Some("/bin/sh".into()));
        assert_eq!(
            listed_shell(Some(dev), "/usr/bin/zsh\n"),
            Some("/usr/bin/zsh".into())
        );
        assert_eq!(listed_shell(Some(dev), ""), None);
    }

    #[spectra_core::rt::test]
    async fn argv_monitor_verbatim() {
        assert_eq!(Gsr::new().program, "gpu-screen-recorder");
        let monitor = || Target::Monitor {
            name: "DP-1".into(),
            fps: 144,
        };
        assert_eq!(
            args_of(|d| job(monitor(), true, &["-q", "high"], d)).await,
            [
                "-w",
                "DP-1",
                "-f",
                "144",
                "-a",
                "default_output",
                "-v",
                "no",
                "-q",
                "high",
                "-o",
                "<temp>"
            ]
        );
        assert_eq!(
            args_of(|d| job(monitor(), false, &[], d)).await,
            ["-w", "DP-1", "-f", "144", "-v", "no", "-o", "<temp>"]
        );
    }

    #[spectra_core::rt::test]
    async fn argv_region_verbatim() {
        let region = || Target::Region {
            geometry: "200x100+5+6".into(),
            fps: 60,
        };
        assert_eq!(
            args_of(|d| job(region(), true, &["-k", "h264"], d)).await,
            [
                "-w",
                "region",
                "-region",
                "200x100+5+6",
                "-f",
                "60",
                "-a",
                "default_output",
                "-v",
                "no",
                "-k",
                "h264",
                "-o",
                "<temp>"
            ]
        );
        assert_eq!(
            args_of(|d| job(region(), false, &[], d)).await,
            [
                "-w",
                "region",
                "-region",
                "200x100+5+6",
                "-f",
                "60",
                "-v",
                "no",
                "-o",
                "<temp>"
            ]
        );
    }

    /// Loops until a signal; writes `ready` once its traps are set.
    fn looping(traps: &str) -> String {
        format!("cd \"${{0%/*}}\"\n{traps}\necho up > ready\nwhile :; do sleep 0.05; done")
    }

    fn monitor_job(d: &Path) -> RecordJob {
        job(
            Target::Monitor {
                name: "DP-1".into(),
                fps: 60,
            },
            false,
            &[],
            d,
        )
    }

    #[spectra_core::rt::test]
    async fn stop_sends_sigint_and_wait_returns() {
        let d = tempfile::tempdir().unwrap();
        let body = looping("trap 'echo int > got; exit 7' INT");
        let g = Gsr::with_program(&stand_in(d.path(), &body));
        let mut r = start(&g, monitor_job(d.path()));
        let mut reap = Reap(Some(r.pid()));
        file_says(&d.path().join("ready"), "up").await;
        r.stop().unwrap();
        let exit = spectra_core::rt::time::timeout(Duration::from_secs(10), r.wait())
            .await
            .unwrap();
        reap.0 = None;
        assert_eq!(
            exit,
            Exit {
                success: false,
                detail: "status 7".into()
            }
        );
        file_says(&d.path().join("got"), "int").await;
        // Already reaped: nothing is signalled, and wait still answers.
        r.stop().unwrap();
        r.pause().unwrap();
        r.kill().unwrap();
        assert_eq!(r.wait().await.detail, "status 7");
    }

    #[spectra_core::rt::test]
    async fn wait_is_cancel_safe() {
        let d = tempfile::tempdir().unwrap();
        let body = looping("trap 'exit 0' INT");
        let g = Gsr::with_program(&stand_in(d.path(), &body));
        let mut r = start(&g, monitor_job(d.path()));
        let mut reap = Reap(Some(r.pid()));
        file_says(&d.path().join("ready"), "up").await;
        assert!(
            spectra_core::rt::time::timeout(Duration::from_millis(20), r.wait())
                .await
                .is_err()
        );
        r.stop().unwrap();
        let exit = spectra_core::rt::time::timeout(Duration::from_secs(10), r.wait())
            .await
            .unwrap();
        reap.0 = None;
        assert!(exit.success);
    }

    #[spectra_core::rt::test]
    async fn pause_sends_sigusr2() {
        let d = tempfile::tempdir().unwrap();
        let body = looping("trap 'echo usr2 > got' USR2");
        let g = Gsr::with_program(&stand_in(d.path(), &body));
        let r = start(&g, monitor_job(d.path()));
        let _reap = Reap(Some(r.pid()));
        file_says(&d.path().join("ready"), "up").await;
        let mut r = r;
        r.pause().unwrap();
        file_says(&d.path().join("got"), "usr2").await;
    }

    #[spectra_core::rt::test]
    async fn kill_ends_a_recorder_that_ignores_stop() {
        let d = tempfile::tempdir().unwrap();
        let body = looping("trap '' INT");
        let g = Gsr::with_program(&stand_in(d.path(), &body));
        let mut r = start(&g, monitor_job(d.path()));
        let mut reap = Reap(Some(r.pid()));
        file_says(&d.path().join("ready"), "up").await;
        r.stop().unwrap();
        assert!(
            spectra_core::rt::time::timeout(Duration::from_millis(100), r.wait())
                .await
                .is_err()
        );
        r.kill().unwrap();
        let exit = spectra_core::rt::time::timeout(Duration::from_secs(10), r.wait())
            .await
            .unwrap();
        reap.0 = None;
        assert_eq!(exit.detail, "signal 9");
    }

    #[spectra_core::rt::test]
    async fn adopt_refuses_other_process() {
        let d = tempfile::tempdir().unwrap();
        let g = Gsr::with_program(&d.path().join(NAME));
        let mut other = std::process::Command::new("sleep")
            .arg("30")
            .spawn()
            .unwrap();
        let pid = other.id();
        assert!(g.adopt(pid).is_none());
        assert!(g.adopt(0).is_none());
        assert!(g.adopt(u32::MAX).is_none());
        assert!(
            other.try_wait().unwrap().is_none(),
            "adopt must not touch it"
        );
        other.kill().unwrap();
        other.wait().unwrap();
        assert!(g.adopt(pid).is_none(), "gone");
    }

    #[spectra_core::rt::test]
    async fn adopted_recording_stops_and_wait_polls() {
        let d = tempfile::tempdir().unwrap();
        let body = looping("trap 'echo int > got; exit 0' INT\ntrap 'echo usr2 > paused' USR2");
        let g = Gsr::with_program(&stand_in(d.path(), &body));
        // The first handle stays to reap the child, as init would.
        let mut first = start(&g, monitor_job(d.path()));
        let mut reap = Reap(Some(first.pid()));
        file_says(&d.path().join("ready"), "up").await;
        let mut adopted = g.adopt(first.pid()).expect("comm matches");
        assert_eq!(adopted.pid(), first.pid());
        adopted.pause().unwrap();
        file_says(&d.path().join("paused"), "usr2").await;
        assert!(
            spectra_core::rt::time::timeout(Duration::from_millis(700), adopted.wait())
                .await
                .is_err(),
            "still running"
        );
        adopted.stop().unwrap();
        file_says(&d.path().join("got"), "int").await;
        // Unreaped, so a zombie for now: wait must see through that.
        let exit = spectra_core::rt::time::timeout(Duration::from_secs(10), adopted.wait())
            .await
            .unwrap();
        assert_eq!(exit.detail, "unknown status");
        first.wait().await;
        reap.0 = None;
    }

    #[test]
    fn comm_is_cut_to_15_bytes() {
        assert_eq!(
            comm_of(Path::new("/x/gpu-screen-recorder").as_os_str()),
            b"gpu-screen-reco"
        );
        assert_eq!(comm_of(std::ffi::OsStr::new("sh")), b"sh");
    }

    #[spectra_core::rt::test]
    async fn own_process_group() {
        let d = tempfile::tempdir().unwrap();
        let g = Gsr::with_program(&stand_in(d.path(), &looping("")));
        let r = start(&g, monitor_job(d.path()));
        let _reap = Reap(Some(r.pid()));
        file_says(&d.path().join("ready"), "up").await;
        let pgid = rustix::process::getpgid(Pid::from_raw(r.pid() as i32)).unwrap();
        assert_eq!(pgid.as_raw_pid() as u32, r.pid());
        assert_ne!(pgid, rustix::process::getpgrp());
    }
}

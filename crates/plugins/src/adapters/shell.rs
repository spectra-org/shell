//! The real spawner: `sh -c` in its own process group, stdout and stderr
//! as lines; dropping a command kills the group (a pipeline's every part).

use std::io;
use std::os::unix::process::CommandExt;
use std::process::Stdio;

use spectra_core::rt::BoxFuture;
use spectra_core::rt::io::{AsyncBufReadExt, AsyncRead, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::process::{Child, Command};
use spectra_core::rt::sync::mpsc;

use crate::ports::spawn::{Out, Proc, Spawner};

pub struct ShellSpawner;

struct ShellProc {
    child: Child,
    pgid: Option<rustix::process::Pid>,
    lines: mpsc::UnboundedReceiver<Out>,
    exit: Option<Out>,
    /// Lines for its stdin, written by a task (`program` only).
    input: Option<mpsc::UnboundedSender<String>>,
}

fn pump<R: AsyncRead + Unpin + Send + 'static>(
    r: Option<R>,
    tx: mpsc::UnboundedSender<Out>,
    wrap: fn(String) -> Out,
) {
    let Some(r) = r else { return };
    spectra_core::rt::spawn(async move {
        let mut lines = BufReader::new(r).lines();
        while let Ok(Some(l)) = lines.next_line().await {
            if tx.send(wrap(l)).is_err() {
                break;
            }
        }
    });
}

/// Writes queued lines to a child's stdin until it closes or the sender goes.
fn feed<W: spectra_core::rt::io::AsyncWrite + Unpin + Send + 'static>(
    w: Option<W>,
) -> Option<mpsc::UnboundedSender<String>> {
    let mut w = w?;
    let (tx, mut rx) = mpsc::unbounded_channel::<String>();
    spectra_core::rt::spawn(async move {
        while let Some(mut l) = rx.recv().await {
            l.push('\n');
            if w.write_all(l.as_bytes()).await.is_err() || w.flush().await.is_err() {
                break;
            }
        }
    });
    Some(tx)
}

/// Starts `c` in its own process group, stdout and stderr as lines.
fn start(mut c: std::process::Command, stdin: bool) -> io::Result<Box<dyn Proc>> {
    c.process_group(0);
    // The std command's stdio is not carried over: set it here.
    let mut child = Command::from(c)
        .stdin(if stdin { Stdio::piped() } else { Stdio::null() })
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()?;
    let (tx, lines) = mpsc::unbounded_channel();
    pump(child.stdout.take(), tx.clone(), Out::Stdout);
    pump(child.stderr.take(), tx, Out::Stderr);
    let input = feed(child.stdin.take());
    let pgid = rustix::process::Pid::from_raw(child.id() as i32);
    Ok(Box::new(ShellProc {
        child,
        pgid,
        lines,
        exit: None,
        input,
    }))
}

impl Spawner for ShellSpawner {
    fn shell(&self, cmd: &str, env: &[(String, String)]) -> io::Result<Box<dyn Proc>> {
        let mut c = std::process::Command::new("sh");
        c.arg("-c").arg(cmd).envs(env.iter().map(|(k, v)| (k, v)));
        start(c, false)
    }

    fn program(&self, argv: &[String], env: &[(String, String)]) -> io::Result<Box<dyn Proc>> {
        let (prog, args) = argv
            .split_first()
            .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "empty argv"))?;
        let mut c = std::process::Command::new(prog);
        c.args(args).envs(env.iter().map(|(k, v)| (k, v)));
        start(c, true)
    }
    fn detached(&self, argv: &[String]) -> io::Result<()> {
        let (prog, args) = argv
            .split_first()
            .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "empty argv"))?;
        let mut c = std::process::Command::new(prog);
        c.args(args)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .process_group(0);
        let mut child = c.spawn()?;
        // Reaped on a blocking thread: no zombie, nothing waits on it.
        spectra_core::rt::spawn_blocking(move || {
            let _ = child.wait();
        });
        Ok(())
    }
}

impl Proc for ShellProc {
    fn next(&mut self) -> BoxFuture<'_, Out> {
        Box::pin(async move {
            if let Some(e) = &self.exit {
                return e.clone();
            }
            if let Some(o) = self.lines.recv().await {
                return o;
            }
            let code = self.child.status().await.ok().and_then(|s| s.code());
            self.pgid = None;
            let e = Out::Exit(code);
            self.exit = Some(e.clone());
            e
        })
    }

    fn send(&mut self, line: &str) -> bool {
        self.exit.is_none()
            && self
                .input
                .as_ref()
                .is_some_and(|i| i.send(line.to_string()).is_ok())
    }
}

impl Drop for ShellProc {
    fn drop(&mut self) {
        if let Some(pid) = self.pgid {
            let _ = rustix::process::kill_process_group(pid, rustix::process::Signal::TERM);
            let _ = self.child.kill();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[spectra_core::rt::test]
    async fn lines_then_exit() {
        let mut p = ShellSpawner
            .shell(
                "echo a; echo b >&2; echo \"$X\"; exit 3",
                &[("X".into(), "x".into())],
            )
            .unwrap();
        let mut got = Vec::new();
        loop {
            let o = p.next().await;
            let end = matches!(o, Out::Exit(_));
            got.push(o);
            if end {
                break;
            }
        }
        assert!(got.contains(&Out::Stdout("a".into())), "{got:?}");
        assert!(got.contains(&Out::Stderr("b".into())));
        assert!(got.contains(&Out::Stdout("x".into())));
        assert_eq!(got.last(), Some(&Out::Exit(Some(3))));
        assert_eq!(p.next().await, Out::Exit(Some(3)));
    }

    #[spectra_core::rt::test]
    async fn a_program_reads_its_stdin() {
        let argv: Vec<String> = ["sh", "-c", "read a; echo \"got $a $Y\"; read b; exit 4"]
            .map(String::from)
            .to_vec();
        let mut p = ShellSpawner
            .program(&argv, &[("Y".into(), "y".into())])
            .unwrap();
        assert!(p.send("hi"));
        assert_eq!(p.next().await, Out::Stdout("got hi y".into()));
        assert!(p.send("bye"));
        assert_eq!(p.next().await, Out::Exit(Some(4)));
        assert!(!p.send("late"), "no stdin after the exit");
    }

    #[spectra_core::rt::test]
    async fn dropping_kills_the_group() {
        let dir = tempfile::tempdir().unwrap();
        let f = dir.path().join("pid");
        let cmd = format!("sleep 30 & echo $! > {}; wait", f.display());
        let p = ShellSpawner.shell(&cmd, &[]).unwrap();
        let t = std::time::Instant::now();
        while !f.exists() && t.elapsed().as_secs() < 5 {
            spectra_core::rt::time::sleep(std::time::Duration::from_millis(20)).await;
        }
        let pid: i32 = std::fs::read_to_string(&f).unwrap().trim().parse().unwrap();
        drop(p);
        spectra_core::rt::time::sleep(std::time::Duration::from_millis(200)).await;
        let alive = std::fs::read_to_string(format!("/proc/{pid}/stat"))
            .map(|s| !s.contains(") Z "))
            .unwrap_or(false);
        assert!(!alive, "the background sleep died with the group");
    }
}

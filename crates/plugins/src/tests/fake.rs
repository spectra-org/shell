//! A fake spawner: each command plays a script; every start, detached
//! program and line sent to a program's stdin is recorded.

use std::collections::{HashMap, VecDeque};
use std::io;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use spectra_core::rt::BoxFuture;

use crate::ports::spawn::{Out, Proc, Spawner};

#[derive(Clone, Debug)]
pub enum Step {
    Out(Out),
    Sleep(Duration),
    /// Waits until a line containing this text was sent to its stdin.
    Await(String),
    /// A `Sleep` under way (so a dropped `next` loses no time).
    Until(spectra_core::rt::time::Instant),
}

pub fn out(l: &str) -> Step {
    Step::Out(Out::Stdout(l.into()))
}
pub fn err(l: &str) -> Step {
    Step::Out(Out::Stderr(l.into()))
}
pub fn exit(c: i32) -> Step {
    Step::Out(Out::Exit(Some(c)))
}

#[derive(Default)]
pub struct State {
    /// Per command: the scripts of its next starts; the last one repeats.
    pub scripts: HashMap<String, VecDeque<Vec<Step>>>,
    pub started: Vec<String>,
    pub detached: Vec<Vec<String>>,
    /// The lines sent to programs' stdin, in order.
    pub sent: Vec<String>,
}

#[derive(Clone, Default)]
pub struct Fake(pub Arc<Mutex<State>>);

impl Fake {
    pub fn script(&self, cmd: &str, steps: Vec<Step>) -> &Self {
        self.0
            .lock()
            .unwrap()
            .scripts
            .entry(cmd.into())
            .or_default()
            .push_back(steps);
        self
    }
    pub fn starts(&self, cmd: &str) -> usize {
        self.0
            .lock()
            .unwrap()
            .started
            .iter()
            .filter(|c| *c == cmd)
            .count()
    }
    pub fn detached(&self) -> Vec<Vec<String>> {
        self.0.lock().unwrap().detached.clone()
    }
    pub fn sent(&self) -> Vec<String> {
        self.0.lock().unwrap().sent.clone()
    }

    fn start(&self, cmd: &str) -> Box<dyn Proc> {
        let mut s = self.0.lock().unwrap();
        s.started.push(cmd.into());
        let q = s.scripts.entry(cmd.into()).or_default();
        let steps = if q.len() > 1 {
            q.pop_front().unwrap()
        } else {
            q.front().cloned().unwrap_or_else(|| vec![exit(0)])
        };
        let seen = s.sent.len();
        Box::new(FakeProc {
            steps: steps.into(),
            exit: None,
            fake: self.clone(),
            seen,
        })
    }
}

struct FakeProc {
    steps: VecDeque<Step>,
    exit: Option<Out>,
    fake: Fake,
    /// Sent lines `Await` has looked past (those before this start too).
    seen: usize,
}

impl Proc for FakeProc {
    fn next(&mut self) -> BoxFuture<'_, Out> {
        Box::pin(async move {
            if let Some(e) = &self.exit {
                return e.clone();
            }
            // Steps leave the queue only when done: `next` may be dropped
            // (a `select!`) and called again.
            loop {
                match self.steps.front().cloned() {
                    Some(Step::Sleep(d)) => {
                        self.steps[0] = Step::Until(spectra_core::rt::time::Instant::now() + d);
                    }
                    Some(Step::Until(t)) => {
                        spectra_core::rt::time::sleep_until(t).await;
                        self.steps.pop_front();
                    }
                    Some(Step::Await(t)) => {
                        let hit = self.fake.0.lock().unwrap().sent[self.seen..]
                            .iter()
                            .position(|l| l.contains(&t));
                        if let Some(i) = hit {
                            self.seen += i + 1;
                            self.steps.pop_front();
                        } else {
                            spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
                        }
                    }
                    Some(Step::Out(o)) => {
                        self.steps.pop_front();
                        if matches!(o, Out::Exit(_)) {
                            self.exit = Some(o.clone());
                        }
                        return o;
                    }
                    // A stream that stays.
                    None => std::future::pending().await,
                }
            }
        })
    }

    fn send(&mut self, line: &str) -> bool {
        if self.exit.is_some() {
            return false;
        }
        self.fake.0.lock().unwrap().sent.push(line.into());
        true
    }
}

impl Spawner for Fake {
    fn shell(&self, cmd: &str, _env: &[(String, String)]) -> io::Result<Box<dyn Proc>> {
        Ok(self.start(cmd))
    }

    /// Scripted under its shell line (`sh -c <line>`), else its argv
    /// joined by spaces.
    fn program(&self, argv: &[String], _env: &[(String, String)]) -> io::Result<Box<dyn Proc>> {
        match argv {
            [sh, c, line] if sh == "sh" && c == "-c" => Ok(self.start(line)),
            _ => Ok(self.start(&argv.join(" "))),
        }
    }

    fn detached(&self, argv: &[String]) -> io::Result<()> {
        self.0.lock().unwrap().detached.push(argv.to_vec());
        Ok(())
    }
}

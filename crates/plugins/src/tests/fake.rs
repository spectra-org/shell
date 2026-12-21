//! A fake spawner: each command plays a script; every start and detached
//! program is recorded.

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
}

struct FakeProc {
    steps: VecDeque<Step>,
    exit: Option<Out>,
}

impl Proc for FakeProc {
    fn next(&mut self) -> BoxFuture<'_, Out> {
        Box::pin(async move {
            if let Some(e) = &self.exit {
                return e.clone();
            }
            loop {
                match self.steps.pop_front() {
                    Some(Step::Sleep(d)) => spectra_core::rt::time::sleep(d).await,
                    Some(Step::Out(o)) => {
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
}

impl Spawner for Fake {
    fn shell(&self, cmd: &str, _env: &[(String, String)]) -> io::Result<Box<dyn Proc>> {
        let mut s = self.0.lock().unwrap();
        s.started.push(cmd.into());
        let q = s.scripts.entry(cmd.into()).or_default();
        let steps = if q.len() > 1 {
            q.pop_front().unwrap()
        } else {
            q.front().cloned().unwrap_or_else(|| vec![exit(0)])
        };
        Ok(Box::new(FakeProc {
            steps: steps.into(),
            exit: None,
        }))
    }

    fn detached(&self, argv: &[String]) -> io::Result<()> {
        self.0.lock().unwrap().detached.push(argv.to_vec());
        Ok(())
    }
}

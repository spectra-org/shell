//! One pick: start the picker's Quickshell process, wait on its socket for
//! `ready` and then its answer (a JSON choice or `cancel`), and always come
//! to an end. Synchronous on purpose: xdph waits on this process anyway.

use std::io::{BufRead, BufReader, ErrorKind};
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::Path;
use std::time::{Duration, Instant};

use crate::xdph::{Choice, Lists, Selection};

/// How the picker ended.
#[derive(Debug, PartialEq, Eq)]
pub enum Outcome {
    /// Print this to xdph.
    Selected(Selection),
    /// Print nothing: the app hears "cancelled".
    Cancel(&'static str),
    /// Spectra's picker never came up: run the fallback.
    Fallback(&'static str),
}

/// The picker process (a fake in tests).
pub trait Picker {
    /// Still running?
    fn running(&mut self) -> bool;
    /// Ends it (a grace period first, then a kill); waits for it.
    fn stop(&mut self);
}

/// Starts the picker, given the socket it is to connect to.
pub trait Launcher {
    fn launch(&self, socket: &Path) -> std::io::Result<Box<dyn Picker>>;
}

pub struct Timing {
    /// From the start until `ready`.
    pub ready: Duration,
    /// From `ready` until the answer.
    pub answer: Duration,
    /// How often the loop looks at the process and the clock.
    pub tick: Duration,
}

impl Timing {
    pub fn new(answer: Duration) -> Timing {
        Timing {
            ready: Duration::from_secs(10),
            answer,
            tick: Duration::from_millis(50),
        }
    }
}

/// A line longer than this ends the pick (cancel).
const MAX_LINE: usize = 4096;

pub fn run(launcher: &dyn Launcher, socket: &Path, lists: &Lists, t: &Timing) -> Outcome {
    let listener = match UnixListener::bind(socket).and_then(|l| {
        l.set_nonblocking(true)?;
        Ok(l)
    }) {
        Ok(l) => l,
        Err(_) => return Outcome::Fallback("no socket"),
    };
    let mut picker = match launcher.launch(socket) {
        Ok(p) => p,
        Err(_) => return Outcome::Fallback("could not start"),
    };
    let outcome = converse(&listener, picker.as_mut(), lists, t);
    picker.stop();
    outcome
}

fn converse(
    listener: &UnixListener,
    picker: &mut dyn Picker,
    lists: &Lists,
    t: &Timing,
) -> Outcome {
    let start = Instant::now();
    let stream = loop {
        match listener.accept() {
            Ok((s, _)) => break s,
            Err(e) if e.kind() == ErrorKind::WouldBlock => {}
            Err(_) => return Outcome::Fallback("socket failed"),
        }
        if !picker.running() {
            return Outcome::Fallback("exited before ready");
        }
        if start.elapsed() >= t.ready {
            return Outcome::Fallback("not ready in time");
        }
        std::thread::sleep(t.tick);
    };
    read_answer(stream, lists, t, start)
}

fn read_answer(stream: UnixStream, lists: &Lists, t: &Timing, start: Instant) -> Outcome {
    if stream.set_nonblocking(false).is_err() || stream.set_read_timeout(Some(t.tick)).is_err() {
        return Outcome::Fallback("socket failed");
    }
    let mut reader = BufReader::new(stream);
    let mut ready_at: Option<Instant> = None;
    let mut line = Vec::new();
    loop {
        match reader.read_until(b'\n', &mut line) {
            Ok(0) => {
                return match ready_at {
                    None => Outcome::Fallback("closed before ready"),
                    Some(_) => Outcome::Cancel("closed"),
                };
            }
            Ok(_) if line.ends_with(b"\n") => {
                let text = String::from_utf8_lossy(&line).trim().to_string();
                line.clear();
                match (ready_at, text.as_str()) {
                    (None, "ready") => ready_at = Some(Instant::now()),
                    (None, _) => return Outcome::Fallback("spoke before ready"),
                    (Some(_), "ready") => {}
                    (Some(_), "cancel") => return Outcome::Cancel("cancelled"),
                    (Some(_), answer) => {
                        return match Choice::parse(answer).and_then(|c| c.check(lists)) {
                            Some(s) => Outcome::Selected(s),
                            None => Outcome::Cancel("not offered"),
                        };
                    }
                }
            }
            // EOF in the middle of a line: the next read says 0.
            Ok(_) => {}
            Err(e) if matches!(e.kind(), ErrorKind::WouldBlock | ErrorKind::TimedOut) => {}
            Err(_) => return Outcome::Cancel("socket failed"),
        }
        if line.len() > MAX_LINE {
            return Outcome::Cancel("line too long");
        }
        match ready_at {
            None if start.elapsed() >= t.ready => return Outcome::Fallback("not ready in time"),
            Some(r) if r.elapsed() >= t.answer => return Outcome::Cancel("timed out"),
            _ => {}
        }
        // A process that went closes the socket: the read above sees what it
        // wrote, then the end.
    }
}

#[cfg(test)]
mod tests;

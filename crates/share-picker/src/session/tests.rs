use std::io::Write;
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};

use crate::xdph::{parse_outputs, parse_windows, parse_workspaces};

use super::*;

/// What the fake picker does, step by step.
#[derive(Clone)]
enum Step {
    Wait(u64),
    Say(&'static str),
    /// Closes the socket (the process "exits").
    Exit,
    /// Never connects; the process "exits" after this many ms.
    DieAfter(u64),
}

struct Fake {
    steps: Vec<Step>,
}

struct FakePicker {
    alive: Arc<AtomicBool>,
    stopped: Arc<AtomicBool>,
}

impl Picker for FakePicker {
    fn running(&mut self) -> bool {
        self.alive.load(Ordering::SeqCst)
    }
    fn stop(&mut self) {
        self.stopped.store(true, Ordering::SeqCst);
        self.alive.store(false, Ordering::SeqCst);
    }
}

impl Launcher for Fake {
    fn launch(&self, socket: &Path) -> std::io::Result<Box<dyn Picker>> {
        let alive = Arc::new(AtomicBool::new(true));
        let stopped = Arc::new(AtomicBool::new(false));
        let (a, s) = (alive.clone(), stopped.clone());
        let steps = self.steps.clone();
        let socket = socket.to_path_buf();
        std::thread::spawn(move || {
            if let Some(Step::DieAfter(ms)) = steps.first() {
                std::thread::sleep(Duration::from_millis(*ms));
                a.store(false, Ordering::SeqCst);
                return;
            }
            let mut conn = UnixStream::connect(&socket).unwrap();
            for step in steps {
                match step {
                    Step::Wait(ms) => std::thread::sleep(Duration::from_millis(ms)),
                    Step::Say(l) => {
                        let _ = conn.write_all(l.as_bytes());
                    }
                    Step::Exit => {
                        drop(conn);
                        a.store(false, Ordering::SeqCst);
                        return;
                    }
                    Step::DieAfter(_) => unreachable!(),
                }
            }
            // Holds the socket open until stopped.
            while !s.load(Ordering::SeqCst) {
                std::thread::sleep(Duration::from_millis(5));
            }
        });
        Ok(Box::new(FakePicker { alive, stopped }))
    }
}

struct Broken;
impl Launcher for Broken {
    fn launch(&self, _: &Path) -> std::io::Result<Box<dyn Picker>> {
        Err(std::io::Error::other("no qs"))
    }
}

fn lists() -> Lists {
    Lists {
        outputs: parse_outputs("4:DP-1:0:0:3440:1440;"),
        windows: parse_windows("11[HC>]kitty[HT>]~[HE>]5[HA>]"),
        workspaces: parse_workspaces("7[HN>]1:1[HM>]1:4:DP-1[HE>]"),
    }
}

fn timing() -> Timing {
    Timing {
        ready: Duration::from_millis(400),
        answer: Duration::from_millis(400),
        tick: Duration::from_millis(5),
    }
}

fn pick(steps: Vec<Step>) -> (Outcome, Duration) {
    let dir = tempfile::tempdir().unwrap();
    let start = Instant::now();
    let o = run(&Fake { steps }, &dir.path().join("s"), &lists(), &timing());
    (o, start.elapsed())
}

fn selected(o: &Outcome) -> Option<String> {
    match o {
        Outcome::Selected(s) => Some(s.line()),
        _ => None,
    }
}

#[test]
fn a_choice_is_answered() {
    let (o, _) = pick(vec![
        Step::Say("ready\n"),
        Step::Wait(20),
        Step::Say("{\"kind\":\"screen\",\"output\":\"DP-1\",\"restore\":true}\n"),
    ]);
    assert_eq!(selected(&o).as_deref(), Some("[SELECTION]r/screen:DP-1\n"));
}

#[test]
fn a_choice_in_pieces_and_then_exit_still_counts() {
    let (o, _) = pick(vec![
        Step::Say("rea"),
        Step::Wait(20),
        Step::Say("dy\n{\"kind\":\"window\","),
        Step::Wait(20),
        Step::Say("\"handle\":11}\n"),
        Step::Exit,
    ]);
    assert_eq!(selected(&o).as_deref(), Some("[SELECTION]/window:11\n"));
}

#[test]
fn cancel_and_esc() {
    let (o, _) = pick(vec![Step::Say("ready\ncancel\n")]);
    assert_eq!(o, Outcome::Cancel("cancelled"));
}

#[test]
fn something_not_offered_cancels() {
    let (o, _) = pick(vec![Step::Say(
        "ready\n{\"kind\":\"window\",\"handle\":99}\n",
    )]);
    assert_eq!(o, Outcome::Cancel("not offered"));
    let (o, _) = pick(vec![Step::Say("ready\nnonsense\n")]);
    assert_eq!(o, Outcome::Cancel("not offered"));
}

#[test]
fn no_answer_times_out_and_stops_the_picker() {
    let (o, took) = pick(vec![Step::Say("ready\n")]);
    assert_eq!(o, Outcome::Cancel("timed out"));
    assert!(took >= Duration::from_millis(400) && took < Duration::from_secs(3));
}

#[test]
fn a_crash_after_ready_cancels() {
    let (o, _) = pick(vec![Step::Say("ready\n"), Step::Wait(30), Step::Exit]);
    assert_eq!(o, Outcome::Cancel("closed"));
}

#[test]
fn trouble_before_ready_falls_back() {
    let (o, _) = pick(vec![Step::DieAfter(30)]);
    assert_eq!(o, Outcome::Fallback("exited before ready"));
    let (o, _) = pick(vec![Step::Exit]);
    assert_eq!(o, Outcome::Fallback("closed before ready"));
    let (o, took) = pick(vec![Step::Wait(2000)]);
    assert_eq!(o, Outcome::Fallback("not ready in time"));
    assert!(took < Duration::from_secs(3));
    let (o, _) = pick(vec![Step::Say(
        "{\"kind\":\"screen\",\"output\":\"DP-1\"}\n",
    )]);
    assert_eq!(o, Outcome::Fallback("spoke before ready"));
    let dir = tempfile::tempdir().unwrap();
    let o = run(&Broken, &dir.path().join("s"), &lists(), &timing());
    assert_eq!(o, Outcome::Fallback("could not start"));
}

#[test]
fn a_flood_cancels() {
    let long: &'static str = Box::leak("x".repeat(10_000).into_boxed_str());
    let (o, _) = pick(vec![Step::Say("ready\n"), Step::Say(long)]);
    assert_eq!(o, Outcome::Cancel("line too long"));
}

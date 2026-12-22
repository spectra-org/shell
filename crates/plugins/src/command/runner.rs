//! One program's runner in `interval` or `stream` mode: runs `exec`, turns
//! lines into values, restarts with backoff and stops after the last try.
//! Reports to the registry; never publishes itself.

use std::sync::Arc;
use std::time::Duration;

use spectra_core::model::{CustomMode, Health, ModuleView};
use spectra_core::rt::sync::mpsc::UnboundedReceiver;
use spectra_core::rt::time::{Instant, sleep_until};

use crate::command::line::{self, FORMAT, Line, Parsed};
use crate::health::backoff::{Backoff, STABLE};
use crate::health::{Report, Reporter};
use crate::log::PluginLog;
use crate::ports::spawn::{Out, Proc, Spawner};
use crate::program::Program;

/// The longest one `interval` run may take before it is killed.
pub const RUN_TIMEOUT: Duration = Duration::from_secs(30);

/// What the registry's loop asks a runner.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Control {
    /// Start again now, the tries reset (Settings, `spectra plugin restart`).
    Restart,
    /// Run again now (`interval` mode, after a click); a stream ignores it.
    Refresh,
    /// Run again now with this message (JSON) in `SPECTRA_MESSAGE`: its
    /// look's `send` (`interval` mode; a stream drops it).
    Message(String),
}

pub struct Runner {
    pub prog: Program,
    pub spawner: Arc<dyn Spawner>,
    pub log: PluginLog,
    pub report: Reporter,
}

enum End {
    Ok,
    Restart,
    Failed(String),
    Incompatible(String),
    /// The registry's loop is gone.
    Closed,
}

enum Wake {
    Time,
    Restart,
    Refresh,
    Message(String),
    Closed,
}

async fn wait(until: Option<Instant>, ctl: &mut UnboundedReceiver<Control>) -> Wake {
    let time = async {
        match until {
            Some(t) => sleep_until(t).await,
            None => std::future::pending().await,
        }
    };
    spectra_core::select! {
        () = time => Wake::Time,
        c = ctl.recv() => match c {
            Some(Control::Restart) => Wake::Restart,
            Some(Control::Refresh) => Wake::Refresh,
            Some(Control::Message(m)) => Wake::Message(m),
            None => Wake::Closed,
        },
    }
}

fn exit_reason(code: Option<i32>, last_err: &str) -> String {
    let code = code.map_or("a signal".to_string(), |c| format!("exit {c}"));
    if last_err.is_empty() {
        format!("stopped ({code})")
    } else {
        format!("stopped ({code}): {last_err}")
    }
}

impl Runner {
    fn view(&self, l: Line) -> ModuleView {
        let m = &self.prog.cfg;
        ModuleView {
            icon: if l.icon.is_empty() {
                m.icon.clone()
            } else {
                l.icon
            },
            text: l.text,
            alt: l.alt,
            tooltip: l.tooltip,
            state: l.state,
            class: l.class,
            percentage: l.percentage,
            private: m.private,
            actions: m.actions().into_iter().map(String::from).collect(),
            menu: m.menu.is_some(),
            rows: Vec::new(),
            data: l.data,
        }
    }

    fn health(&self, health: Health, reason: &str, b: &Backoff, retry: Option<Duration>) {
        self.report.send(Report::Health {
            health,
            reason: reason.to_string(),
            tries: b.tries(),
            retry_s: retry.map(|d| d.as_secs() as u32),
            tail: self.log.tail(),
        });
    }

    /// A value line: shown, and the module counts as running.
    fn value(&self, l: Line) {
        self.report.send(Report::Value(self.view(l)));
        self.report.send(Report::health(Health::Running, ""));
    }

    /// One line; `Some` ends the run (a format this Spectra doesn't read).
    fn line(&self, text: &str) -> Option<End> {
        match line::parse(text) {
            Parsed::Value(l) => self.value(l),
            Parsed::Version(v) if v > FORMAT => {
                return Some(End::Incompatible(format!(
                    "needs command line format {v}; this Spectra reads {FORMAT}"
                )));
            }
            Parsed::Version(_) | Parsed::Empty => {}
            Parsed::Bad(why) => {
                self.log.line(&format!("line skipped, {why}: {text}"));
                self.report
                    .send(Report::Warning(Some(format!("a line was {why}"))));
            }
        }
        None
    }

    fn start(&self, message: Option<&str>) -> Result<Box<dyn Proc>, End> {
        let mut env = self.prog.env();
        if let Some(m) = message {
            env.push(("SPECTRA_MESSAGE".into(), m.to_string()));
        }
        self.spawner
            .shell(&self.prog.line(&self.prog.cfg.exec), &env)
            .map_err(|e| End::Failed(format!("can't start: {e}")))
    }

    async fn stream(&self, ctl: &mut UnboundedReceiver<Control>) -> End {
        let mut p = match self.start(None) {
            Ok(p) => p,
            Err(e) => return e,
        };
        let mut last_err = String::new();
        loop {
            spectra_core::select! {
                o = p.next() => match o {
                    Out::Stdout(l) => {
                        if let Some(end) = self.line(&l) {
                            return end;
                        }
                    }
                    Out::Stderr(l) => {
                        self.log.line(&l);
                        last_err = l;
                    }
                    Out::Exit(c) => return End::Failed(exit_reason(c, &last_err)),
                },
                c = ctl.recv() => match c {
                    Some(Control::Restart) => return End::Restart,
                    Some(Control::Refresh) => {}
                    Some(Control::Message(_)) => {
                        self.log.line("a message from the look dropped: a stream gets none");
                    }
                    None => return End::Closed,
                },
            }
        }
    }

    async fn interval(&self, ctl: &mut UnboundedReceiver<Control>, message: Option<&str>) -> End {
        let mut p = match self.start(message) {
            Ok(p) => p,
            Err(e) => return e,
        };
        let deadline = Instant::now() + RUN_TIMEOUT;
        let (mut out, mut last_err) = (Vec::new(), String::new());
        loop {
            spectra_core::select! {
                o = p.next() => match o {
                    Out::Stdout(l) => out.push(l),
                    Out::Stderr(l) => {
                        self.log.line(&l);
                        last_err = l;
                    }
                    Out::Exit(Some(0)) => break,
                    Out::Exit(c) => return End::Failed(exit_reason(c, &last_err)),
                },
                () = sleep_until(deadline) => {
                    return End::Failed(format!("took over {} s; killed", RUN_TIMEOUT.as_secs()));
                }
                c = ctl.recv() => match c {
                    Some(Control::Restart) => return End::Restart,
                    // Taken after this run; a message waits for its own.
                    Some(Control::Refresh) | Some(Control::Message(_)) => {}
                    None => return End::Closed,
                },
            }
        }
        // The last value wins; no output is a value without text.
        let mut last = Line::default();
        for l in &out {
            match line::parse(l) {
                Parsed::Value(v) => last = v,
                _ => {
                    if let Some(end) = self.line(l) {
                        return end;
                    }
                }
            }
        }
        self.value(last);
        End::Ok
    }

    pub async fn run(self, mut ctl: UnboundedReceiver<Control>) {
        let mut b = Backoff::default();
        let every = Duration::from_secs(self.prog.cfg.interval.into());
        self.health(Health::Starting, "", &b, None);
        let mut message = None;
        loop {
            let started = Instant::now();
            let end = match self.prog.cfg.mode {
                CustomMode::Stream => self.stream(&mut ctl).await,
                // `running` is the process runner's; never started here.
                CustomMode::Interval | CustomMode::Running => {
                    self.interval(&mut ctl, message.take().as_deref()).await
                }
            };
            let wake = match end {
                End::Closed => return,
                End::Restart => {
                    self.log.line("restarted by hand");
                    b.reset();
                    continue;
                }
                End::Ok => {
                    b.reset();
                    wait(Some(Instant::now() + every), &mut ctl).await
                }
                End::Incompatible(why) => {
                    self.log.line(&why);
                    self.health(Health::Incompatible, &why, &b, None);
                    wait(None, &mut ctl).await
                }
                End::Failed(why) => {
                    if started.elapsed() >= STABLE {
                        b.reset();
                    }
                    self.log.line(&why);
                    match b.fail() {
                        Some(d) => {
                            let max = Backoff::max_tries();
                            self.log.line(&format!(
                                "restart in {} s ({}/{max})",
                                d.as_secs(),
                                b.tries()
                            ));
                            self.health(Health::BackingOff, &why, &b, Some(d));
                            let until = Instant::now() + d;
                            loop {
                                match wait(Some(until), &mut ctl).await {
                                    Wake::Refresh | Wake::Message(_) => continue,
                                    w => break w,
                                }
                            }
                        }
                        None => {
                            self.log.line("giving up");
                            let why = format!("{why} · gave up after {} tries", b.tries());
                            self.health(Health::Stopped, &why, &b, None);
                            loop {
                                match wait(None, &mut ctl).await {
                                    Wake::Refresh | Wake::Message(_) => continue,
                                    w => break w,
                                }
                            }
                        }
                    }
                }
            };
            match wake {
                Wake::Closed => return,
                Wake::Restart => {
                    self.log.line("restarted by hand");
                    b.reset();
                    self.health(Health::Starting, "", &b, None);
                }
                Wake::Message(m) => message = Some(m),
                Wake::Time | Wake::Refresh => {}
            }
        }
    }
}

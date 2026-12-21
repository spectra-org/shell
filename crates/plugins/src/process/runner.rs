//! One process plugin's runner (tier 3): starts its program, waits for its
//! `hello`, answers `welcome`, turns its messages into reports and passes
//! the user's clicks on; restarts with the shared backoff. Reports to the
//! registry; never publishes itself.

use std::collections::VecDeque;
use std::sync::Arc;
use std::time::Duration;

use serde_json::Value;
use spectra_core::model::Health;
use spectra_core::rt::sync::mpsc::UnboundedReceiver;
use spectra_core::rt::time::{Instant, sleep_until};

use super::launch::Launch;
use super::messages::Session;
use super::proto::{self, Msg};
use crate::health::backoff::{Backoff, STABLE};
use crate::health::{Report, Reporter};
use crate::log::PluginLog;
use crate::ports::spawn::{Out, Spawner};

/// How long a started plugin has to say `hello`.
pub const HELLO_TIMEOUT: Duration = Duration::from_secs(10);
/// How long a plugin has to exit after `stop` before its group is killed.
pub const STOP_GRACE: Duration = Duration::from_secs(1);
/// What the registry's loop asks a process runner.
#[derive(Clone, Debug, PartialEq)]
pub enum Control {
    /// Start again now, the tries reset.
    Restart,
    /// A message for the plugin (dropped while it isn't up).
    Send(Msg),
    Sharing(bool),
    /// The daemon stops: `stop`, a short grace, then the group is killed.
    Stop,
}

pub struct ProcRunner {
    pub launch: Launch,
    pub settings: Value,
    pub sharing: bool,
    pub spawner: Arc<dyn Spawner>,
    pub log: PluginLog,
    pub report: Reporter,
}

pub(super) enum End {
    Restart,
    Failed(String),
    Incompatible(String),
    Closed,
}

enum Wake {
    Time,
    Restart,
    Closed,
}

impl ProcRunner {
    fn health(&self, health: Health, reason: &str, b: &Backoff, retry: Option<Duration>) {
        self.report.send(Report::Health {
            health,
            reason: reason.to_string(),
            tries: b.tries(),
            retry_s: retry.map(|d| d.as_secs() as u32),
            tail: self.log.tail(),
        });
    }

    /// Waits for `until` (`None`: for ever) or the loop's word; keeps the
    /// sharing state for the next `welcome`.
    async fn wait(&mut self, until: Option<Instant>, ctl: &mut UnboundedReceiver<Control>) -> Wake {
        loop {
            let time = async {
                match until {
                    Some(t) => sleep_until(t).await,
                    None => std::future::pending().await,
                }
            };
            spectra_core::select! {
                () = time => return Wake::Time,
                c = ctl.recv() => match c {
                    Some(Control::Restart) => return Wake::Restart,
                    Some(Control::Sharing(on)) => self.sharing = on,
                    Some(Control::Send(_)) => {}
                    Some(Control::Stop) | None => return Wake::Closed,
                },
            }
        }
    }

    async fn session(
        &mut self,
        ctl: &mut UnboundedReceiver<Control>,
        notes: &mut VecDeque<Instant>,
    ) -> End {
        let mut env = self.launch.env.clone();
        env.push(("SPECTRA_PLUGIN".into(), self.report.name().to_string()));
        env.push(("SPECTRA_PLUGIN_API".into(), proto::api()));
        let mut p = match self.spawner.program(&self.launch.argv, &env) {
            Ok(p) => p,
            Err(e) => return End::Failed(format!("can't start {}: {e}", self.launch.argv[0])),
        };
        let hello_by = Instant::now() + HELLO_TIMEOUT;
        let mut s = Session::default();
        loop {
            let waiting = !s.hello;
            let timer = async {
                if waiting {
                    sleep_until(hello_by).await
                } else {
                    std::future::pending().await
                }
            };
            spectra_core::select! {
                o = p.next() => match o {
                    Out::Stdout(l) => {
                        if let Some(end) = self.message(&mut s, p.as_mut(), &l, notes) {
                            return end;
                        }
                    }
                    Out::Stderr(l) => {
                        self.log.line(&l);
                        s.last_err = l;
                    }
                    Out::Exit(c) => {
                        let code = c.map_or("a signal".to_string(), |c| format!("exit {c}"));
                        return End::Failed(if s.last_err.is_empty() {
                            format!("stopped ({code})")
                        } else {
                            format!("stopped ({code}): {}", s.last_err)
                        });
                    }
                },
                () = timer => {
                    return End::Failed(format!("no hello within {} s", HELLO_TIMEOUT.as_secs()));
                }
                c = ctl.recv() => match c {
                    Some(Control::Restart) => {
                        p.send(&Msg::Stop.line());
                        return End::Restart;
                    }
                    Some(Control::Send(m)) => {
                        if s.hello {
                            p.send(&m.line());
                        }
                    }
                    Some(Control::Sharing(on)) => {
                        self.sharing = on;
                        if s.hello {
                            p.send(&Msg::Sharing(on).line());
                        }
                    }
                    Some(Control::Stop) | None => {
                        p.send(&Msg::Stop.line());
                        let grace = sleep_until(Instant::now() + STOP_GRACE);
                        let exit = async {
                            while !matches!(p.next().await, Out::Exit(_)) {}
                        };
                        spectra_core::select! {
                            () = grace => {},
                            () = exit => {},
                        }
                        return End::Closed;
                    }
                },
            }
        }
    }

    pub async fn run(mut self, mut ctl: UnboundedReceiver<Control>) {
        let mut b = Backoff::default();
        let mut notes = VecDeque::new();
        if let Some(why) = self.launch.api.and_then(proto::incompatible) {
            self.log.line(&why);
            self.health(Health::Incompatible, &why, &b, None);
            while let Wake::Restart | Wake::Time = self.wait(None, &mut ctl).await {}
            return;
        }
        self.health(Health::Starting, "", &b, None);
        loop {
            let started = Instant::now();
            let wake = match self.session(&mut ctl, &mut notes).await {
                End::Closed => return,
                End::Restart => Wake::Restart,
                End::Incompatible(why) => {
                    self.log.line(&why);
                    self.health(Health::Incompatible, &why, &b, None);
                    self.wait(None, &mut ctl).await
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
                            self.wait(Some(Instant::now() + d), &mut ctl).await
                        }
                        None => {
                            self.log.line("giving up");
                            let why = format!("{why} · gave up after {} tries", b.tries());
                            self.health(Health::Stopped, &why, &b, None);
                            self.wait(None, &mut ctl).await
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
                Wake::Time => {}
            }
        }
    }
}

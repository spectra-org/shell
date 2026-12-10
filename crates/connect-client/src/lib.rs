//! The devices in Spectra (170, 175): the daemon is one client of the connect service
//! (`spectra-connect`, spectra-org/connect), as a `host`. While the connect app is
//! on it keeps the service running (starts it when none answers, unless it
//! was quit on purpose: a `bye`, until a service answers again), publishes
//! the devices and their state as `state.connect` (and `ConnectChanged` for the
//! rules), and carries out the shell's `connect` messages. A host gets no SMS:
//! no message text or number ever passes through here.

pub mod feature;
pub mod kinds;
pub use feature::ConnectFeature;

mod command;
mod view;

use std::collections::BTreeMap;
use std::path::PathBuf;
use std::time::Duration;

use spectra_connect_core::launch::{Ask, Build, Once, compare, why};
use spectra_connect_core::protocol::{self, ClientMsg, Role, ServerMsg};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::ConnectOp;
use spectra_core::protocol::ClientMsg as Shell;
use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_servicekit::backoff::Backoff;

use view::View;

const SPAWN_FIRST: Duration = Duration::from_secs(1);
const SPAWN_MAX: Duration = Duration::from_secs(60);
/// A connection closed sooner waits this long before the next try.
const SHORT: Duration = Duration::from_millis(200);

/// Runs `spectra-connect` with these words, detached.
pub type Window = Box<dyn Fn(&[String]) -> std::io::Result<()> + Send + Sync>;

pub struct Opts {
    pub socket: PathBuf,
    /// The connect app is on: keep the service running.
    pub wanted: bool,
    /// `[connect]`: the devices' order, the menu and the bar entry.
    pub config: spectra_connect_core::Config,
    /// Starts `spectra-connect serve`.
    pub spawn: Box<dyn Fn() -> std::io::Result<()> + Send + Sync>,
    /// Runs `spectra-connect <args>` detached (the window).
    pub window: Window,
    /// Which build `spawn` starts (108): a service of another install or
    /// build is asked to quit and started again.
    pub build: Build,
}

fn line(m: &ClientMsg) -> String {
    let mut s = serde_json::to_string(m).expect("a message serializes");
    s.push('\n');
    s
}

fn notice(bus: &Bus, op: ConnectOp, error: impl Into<String>) {
    let body = error.into();
    eprintln!("connect: {}: {body}", command::what(op));
    bus.publish(Event::Notice {
        summary: command::what(op).into(),
        body,
    });
}

/// A shell's `connect` message: `Some(line)` to send to the service.
fn on_shell(bus: &Bus, o: &Opts, m: Shell, seq: &mut u64) -> Option<(u64, ConnectOp, String)> {
    let Shell::Connect { op, device, arg } = m else {
        return None;
    };
    *seq += 1;
    match command::to_service(op, &device, &arg, *seq) {
        None => {
            if let Err(e) = (o.window)(&command::window_args(op, &device, &arg)) {
                notice(bus, op, format!("the connect app did not start: {e}"));
            }
            None
        }
        Some(Err(e)) => {
            notice(bus, op, e);
            None
        }
        Some(Ok(c)) => Some((*seq, op, line(&c))),
    }
}

pub fn run(bus: Bus, o: Opts) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut v = View::new(o.wanted, o.config.clone());
        v.publish(&bus, None);
        if !o.wanted {
            return Ok(());
        }
        let mut may_spawn = true;
        let mut backoff = Backoff::new(SPAWN_FIRST, SPAWN_MAX);
        let mut seq = 0u64;
        let mut once = Once::default();
        // Asked to quit for another build (108): started again at once.
        let mut restarting = false;
        loop {
            if std::mem::take(&mut restarting) {
                may_spawn = true;
                backoff.reset();
            }
            v.publish(&bus, None);
            let Ok(s) = UnixStream::connect(&o.socket).await else {
                if may_spawn
                    && backoff.due()
                    && let Err(e) = (o.spawn)()
                {
                    eprintln!("connect: the service did not start: {e}");
                }
                let sleep = spectra_core::rt::time::sleep(Duration::from_millis(500));
                let mut sleep = std::pin::pin!(sleep);
                loop {
                    spectra_core::select! {
                        () = &mut sleep => break,
                        e = rx.recv() => match e {
                            Ok(Event::Client(m @ Shell::Connect { .. })) => {
                                if let Some((_, op, _)) = on_shell(&bus, &o, m, &mut seq) {
                                    notice(&bus, op, "the connect app is not running");
                                }
                            }
                            Ok(_) | Err(RecvError::Lagged(_)) => {}
                            Err(RecvError::Closed) => return Ok(()),
                        },
                    }
                }
                continue;
            };
            let up = std::time::Instant::now();
            let mut lines = BufReader::new(s.clone()).lines();
            let mut w = s;
            let hello = line(&ClientMsg::Hello {
                client: "spectra".into(),
                role: Role::Host,
            });
            if w.write_all(hello.as_bytes()).await.is_err() {
                continue;
            }
            // Commands sent and not yet done: their seq and what they were.
            let mut sent: BTreeMap<u64, ConnectOp> = BTreeMap::new();
            loop {
                spectra_core::select! {
                    l = lines.next_line() => match l {
                        Ok(Some(l)) => match serde_json::from_str::<ServerMsg>(&l) {
                            Ok(ServerMsg::Hello { version, build, exe, pid }) => {
                                // One answers again: an earlier quit no longer holds.
                                may_spawn = true;
                                // 108: another version, install or build is
                                // stopped and started again from our binary.
                                let r = why(version == protocol::VERSION, compare(&o.build, &Build { exe, id: build }), true);
                                match once.ask(pid, r.is_some()) {
                                    Ask::Replace => {
                                        eprintln!("connect: the service is {}; restarting it", r.unwrap_or_default());
                                        restarting = true;
                                        if w.write_all(line(&ClientMsg::Quit).as_bytes()).await.is_err() {
                                            break;
                                        }
                                    }
                                    Ask::Left => eprintln!("connect: the new service is {} too; left as it is", r.unwrap_or_default()),
                                    Ask::No => {}
                                }
                            }
                            Ok(ServerMsg::State { state }) => v.publish(&bus, Some(&state)),
                            Ok(ServerMsg::Done { seq, error }) => {
                                if let Some(op) = sent.remove(&seq)
                                    && !error.is_empty()
                                {
                                    notice(&bus, op, error);
                                }
                            }
                            // The file chooser closed and its files went out.
                            Ok(ServerMsg::Sent { seq, .. }) => {
                                sent.remove(&seq);
                            }
                            // Quit on purpose: not started again from here
                            // (unless we asked, for another build).
                            Ok(ServerMsg::Bye) => may_spawn = restarting,
                            _ => {}
                        },
                        _ => break,
                    },
                    e = rx.recv() => match e {
                        Ok(Event::Client(m @ Shell::Connect { .. })) => {
                            if let Some((n, op, l)) = on_shell(&bus, &o, m, &mut seq) {
                                if w.write_all(l.as_bytes()).await.is_err() {
                                    notice(&bus, op, "the connect app went away");
                                    break;
                                }
                                sent.insert(n, op);
                            }
                        }
                        Ok(_) | Err(RecvError::Lagged(_)) => {}
                        Err(RecvError::Closed) => return Ok(()),
                    },
                }
            }
            if up.elapsed() >= Duration::from_secs(10) {
                backoff.reset();
            } else if up.elapsed() < SHORT {
                // Turned away (a service stopping): not in a tight loop.
                spectra_core::rt::time::sleep(SHORT).await;
            }
        }
    }
}

#[cfg(test)]
mod tests;

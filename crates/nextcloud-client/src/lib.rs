//! Nextcloud in Spectra (174): the daemon is one client of the sync service
//! (`spectra-nextcloud`, spectra-org/nextcloud). While the app is on it keeps
//! the service running (starts it when none answers, unless it was quit on
//! purpose: a `bye`, until a service answers again, or is not installed),
//! replaces one of another build (108), publishes `state.nextcloud` (counts
//! and states only, `info`) and opens the app's window when a client asks
//! (`nextcloud` `sign_in`, the welcome's step). The service itself never
//! opens a window or a browser; the window opens only on such a press.

pub mod feature;
pub mod info;
pub use feature::NextcloudFeature;
pub use info::{NextcloudInfo, NextcloudPart};

use std::path::PathBuf;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::protocol::{ClientMsg as Daemon, NextcloudOp};
use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_nextcloud_core::launch::{Ask, Build, Once, compare, why};
use spectra_nextcloud_core::protocol::{self, ClientMsg, ServerMsg};
use spectra_servicekit::backoff::Backoff;

const SPAWN_FIRST: Duration = Duration::from_secs(1);
const SPAWN_MAX: Duration = Duration::from_secs(30);
/// A connection closed sooner waits this long before the next try.
const SHORT: Duration = Duration::from_millis(200);

type Launch = Box<dyn Fn() -> std::io::Result<()> + Send + Sync>;

pub struct Opts {
    pub socket: PathBuf,
    /// The app is on (installed unless the config says otherwise).
    pub wanted: bool,
    /// Starts `spectra-nextcloud serve`.
    pub spawn: Launch,
    /// Opens the app's window (`spectra-nextcloud app open`).
    pub open_window: Launch,
    /// Which build `spawn` starts (108).
    pub build: Build,
}

fn line(m: &ClientMsg) -> String {
    let mut s = serde_json::to_string(m).expect("a message serializes");
    s.push('\n');
    s
}

struct Out<'a> {
    bus: &'a Bus,
    last: Option<NextcloudPart>,
}

impl Out<'_> {
    fn publish(&mut self, p: NextcloudPart) {
        if self.last.as_ref() != Some(&p) {
            self.bus.publish(Event::slice(p.clone()));
            self.last = Some(p);
        }
    }

    /// No service answers: the app is there, nothing known yet.
    fn away(&mut self) {
        self.publish(NextcloudPart(Some(NextcloudInfo::default())));
    }
}

/// A client asked for the window: false once the bus is gone.
fn on_bus(e: Result<Event, RecvError>, o: &Opts) -> bool {
    match e {
        Ok(Event::Client(Daemon::Nextcloud {
            op: NextcloudOp::SignIn,
        })) => {
            if let Err(e) = (o.open_window)() {
                eprintln!("nextcloud: the window did not open: {e}");
            }
            true
        }
        Err(RecvError::Closed) => false,
        _ => true,
    }
}

pub fn run(bus: Bus, o: Opts) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        if !o.wanted {
            return Ok(());
        }
        let mut out = Out {
            bus: &bus,
            last: None,
        };
        let mut may_spawn = true;
        let mut backoff = Backoff::new(SPAWN_FIRST, SPAWN_MAX);
        let mut once = Once::default();
        let mut restarting = false;
        loop {
            if std::mem::take(&mut restarting) {
                may_spawn = true;
                backoff.reset();
            }
            out.away();
            let Ok(s) = UnixStream::connect(&o.socket).await else {
                if may_spawn && backoff.due() {
                    match (o.spawn)() {
                        Ok(()) => {}
                        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
                            eprintln!("nextcloud: spectra-nextcloud is not installed; no sync");
                            may_spawn = false;
                        }
                        Err(e) => eprintln!("nextcloud: the service did not start: {e}"),
                    }
                }
                let poll = if backoff.started_within(Duration::from_secs(5)) {
                    Duration::from_millis(100)
                } else {
                    Duration::from_secs(1)
                };
                let sleep = spectra_core::rt::time::sleep(poll);
                let mut sleep = std::pin::pin!(sleep);
                loop {
                    spectra_core::select! {
                        () = &mut sleep => break,
                        e = rx.recv() => if !on_bus(e, &o) { return Ok(()) },
                    }
                }
                continue;
            };
            let up = std::time::Instant::now();
            let mut lines = BufReader::new(s.clone()).lines();
            let mut w = s;
            let hello = line(&ClientMsg::Hello {
                client: "spectra".into(),
            });
            if w.write_all(hello.as_bytes()).await.is_err() {
                continue;
            }
            loop {
                spectra_core::select! {
                    l = lines.next_line() => match l {
                        Ok(Some(l)) => match serde_json::from_str::<ServerMsg>(&l) {
                            Ok(ServerMsg::Hello { version, pid, build }) => {
                                may_spawn = true;
                                // Its hello names no exe: another id is another install (108).
                                let theirs = Build { exe: String::new(), id: build };
                                let r = why(version == protocol::VERSION, compare(&o.build, &theirs), true);
                                match once.ask(pid, r.is_some()) {
                                    Ask::Replace => {
                                        eprintln!("nextcloud: the service is {}; restarting it", r.unwrap_or_default());
                                        restarting = true;
                                        if w.write_all(line(&ClientMsg::Quit).as_bytes()).await.is_err() {
                                            break;
                                        }
                                    }
                                    Ask::Left => eprintln!("nextcloud: the new service is {} too; left as it is", r.unwrap_or_default()),
                                    Ask::No => {}
                                }
                            }
                            Ok(ServerMsg::State { state }) => {
                                out.publish(NextcloudPart(Some(NextcloudInfo::of(&state))));
                            }
                            Ok(ServerMsg::Bye) => may_spawn = restarting,
                            _ => {}
                        },
                        _ => break,
                    },
                    e = rx.recv() => if !on_bus(e, &o) { return Ok(()) },
                }
            }
            if up.elapsed() >= Duration::from_secs(10) {
                backoff.reset();
            } else if up.elapsed() < SHORT {
                spectra_core::rt::time::sleep(SHORT).await;
            }
        }
    }
}

#[cfg(test)]
mod tests;

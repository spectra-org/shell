//! Home in Spectra (088): the daemon is one client of the home service
//! (`spectra-home`, spectra-org/home). While home is on it keeps the service
//! running (starts it when none answers, unless it was quit on purpose: a
//! `bye`, until a service answers again) and
//! tells it Spectra's modes (`host`), so `[react]` runs even without the
//! shell. Nothing else: the shell talks to the service itself, and no HA
//! data or token passes through here.

pub mod feature;
pub use feature::HomeFeature;

use std::path::PathBuf;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::Mode;
use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_home_core::launch::{Ask, Build, Once, compare, why};
use spectra_home_core::protocol::{self, ClientMsg, ServerMsg};
use spectra_servicekit::backoff::Backoff;

const SPAWN_FIRST: Duration = Duration::from_secs(1);
const SPAWN_MAX: Duration = Duration::from_secs(60);
/// A connection closed sooner waits this long before the next try.
const SHORT: Duration = Duration::from_millis(200);

pub struct Opts {
    pub socket: PathBuf,
    /// Home is on (`enable`, or an account added in the app; 106): keep
    /// the service running.
    pub wanted: bool,
    /// Starts `spectra-home serve`.
    pub spawn: Box<dyn Fn() -> std::io::Result<()> + Send + Sync>,
    /// Which build `spawn` starts (108): a service of another install or
    /// build is asked to quit and started again.
    pub build: Build,
}

fn names(m: &[Mode]) -> Vec<String> {
    m.iter().map(|m| m.name().to_string()).collect()
}

fn host(modes: &[String]) -> String {
    protocol::line(&ClientMsg::Host {
        modes: modes.to_vec(),
    })
}

pub fn run(bus: Bus, o: Opts) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        if !o.wanted {
            return Ok(());
        }
        let mut modes: Vec<String> = Vec::new();
        let mut may_spawn = true;
        let mut backoff = Backoff::new(SPAWN_FIRST, SPAWN_MAX);
        let mut once = Once::default();
        // Asked to quit for another build (108): started again at once.
        let mut restarting = false;
        loop {
            if std::mem::take(&mut restarting) {
                may_spawn = true;
                backoff.reset();
            }
            let Ok(s) = UnixStream::connect(&o.socket).await else {
                if may_spawn
                    && backoff.due()
                    && let Err(e) = (o.spawn)()
                {
                    eprintln!("home: the service did not start: {e}");
                }
                let sleep = spectra_core::rt::time::sleep(Duration::from_millis(500));
                let mut sleep = std::pin::pin!(sleep);
                loop {
                    spectra_core::select! {
                        () = &mut sleep => break,
                        e = rx.recv() => match e {
                            Ok(Event::ModesChanged(m)) => modes = names(&m),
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
            let hello = protocol::line(&ClientMsg::Hello {
                client: "spectra".into(),
            });
            if w.write_all(format!("{hello}{}", host(&modes)).as_bytes())
                .await
                .is_err()
            {
                continue;
            }
            loop {
                spectra_core::select! {
                    l = lines.next_line() => match l {
                        Ok(Some(l)) => match serde_json::from_str::<ServerMsg>(&l) {
                            // One answers again (the CLI, the shell): an
                            // earlier quit no longer holds.
                            Ok(ServerMsg::Hello { version, build, exe, pid }) => {
                                may_spawn = true;
                                // 108: another version, install or build is
                                // stopped and started again from our binary.
                                let r = why(version == protocol::VERSION, compare(&o.build, &Build { exe, id: build }), true);
                                match once.ask(pid, r.is_some()) {
                                    Ask::Replace => {
                                        eprintln!("home: the service is {}; restarting it", r.unwrap_or_default());
                                        restarting = true;
                                        if w.write_all(protocol::line(&ClientMsg::Quit).as_bytes()).await.is_err() {
                                            break;
                                        }
                                    }
                                    Ask::Left => eprintln!("home: the new service is {} too; left as it is", r.unwrap_or_default()),
                                    Ask::No => {}
                                }
                            }
                            // Quit on purpose: not started again from here
                            // (unless we asked, for another build).
                            Ok(ServerMsg::Bye) => may_spawn = restarting,
                            _ => {}
                        },
                        _ => break,
                    },
                    e = rx.recv() => match e {
                        Ok(Event::ModesChanged(m)) => {
                            let now = names(&m);
                            if now != modes {
                                modes = now;
                                if w.write_all(host(&modes).as_bytes()).await.is_err() {
                                    break;
                                }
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

//! The vault in Spectra (105): the daemon keeps the vault service
//! (`spectra-vault`, spectra-org/vault) running while the vault is on, so it is
//! there from the session's start (the keyring unlock of 111, the passkey
//! key), not only on first use. It starts the service when none answers,
//! unless it was quit on purpose (a `bye`, until a service answers again).
//!
//! Nothing of the vault passes the daemon: it says `hello` as client
//! "spectra", and the service sends that client no state and no events
//! (only `hello` and `bye`). Lines are read for their `type` only.

pub mod feature;
pub use feature::VaultFeature;

use std::path::PathBuf;
use std::time::Duration;

use serde::Deserialize;
use spectra_core::bus::{Bus, Event};
use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_vault_core::protocol::{self, ClientMsg};

const SPAWN_FIRST: Duration = Duration::from_secs(1);
const SPAWN_MAX: Duration = Duration::from_secs(60);
/// A connection closed sooner waits this long before the next try.
const SHORT: Duration = Duration::from_millis(200);

pub struct Opts {
    pub socket: PathBuf,
    /// The vault is on (installed and not turned off, and not
    /// `SPECTRA_VAULT_AUTOSTART=0`): keep the service running.
    pub wanted: bool,
    /// Starts `spectra-vault serve` (through systemd when a unit owns it).
    pub spawn: Box<dyn Fn() -> std::io::Result<()> + Send + Sync>,
}

/// Only the kind of a line; every other field is skipped unread.
#[derive(Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
enum Seen {
    Hello,
    Bye,
    #[serde(other)]
    Other,
}

fn seen(l: &str) -> Seen {
    serde_json::from_str(l).unwrap_or(Seen::Other)
}

/// Waits `d`, or returns `false` once the bus is gone.
async fn pause(rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>, d: Duration) -> bool {
    let sleep = spectra_core::rt::time::sleep(d);
    let mut sleep = std::pin::pin!(sleep);
    loop {
        spectra_core::select! {
            () = &mut sleep => return true,
            e = rx.recv() => if let Err(RecvError::Closed) = e { return false },
        }
    }
}

pub fn run(bus: Bus, o: Opts) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        if !o.wanted {
            return Ok(());
        }
        let mut may_spawn = true;
        let mut wait = SPAWN_FIRST;
        let mut spawned: Option<std::time::Instant> = None;
        loop {
            let Ok(s) = UnixStream::connect(&o.socket).await else {
                if may_spawn && spawned.is_none_or(|t| t.elapsed() >= wait) {
                    if spawned.is_some() {
                        wait = (wait * 2).min(SPAWN_MAX);
                    }
                    spawned = Some(std::time::Instant::now());
                    if let Err(e) = (o.spawn)() {
                        eprintln!("vault: the service did not start: {e}");
                    }
                }
                if !pause(&mut rx, Duration::from_millis(500)).await {
                    return Ok(());
                }
                continue;
            };
            let up = std::time::Instant::now();
            let mut lines = BufReader::new(s.clone()).lines();
            let mut w = s;
            let hello = protocol::line(&ClientMsg::Hello {
                client: "spectra".into(),
                addon: String::new(),
            });
            if w.write_all(hello.as_bytes()).await.is_err() {
                continue;
            }
            loop {
                spectra_core::select! {
                    l = lines.next_line() => match l {
                        Ok(Some(l)) => match seen(&l) {
                            // One answers again (the CLI, the shell, a
                            // unit): an earlier quit no longer holds.
                            Seen::Hello => may_spawn = true,
                            // Quit on purpose: not started again from here.
                            Seen::Bye => may_spawn = false,
                            Seen::Other => {}
                        },
                        _ => break,
                    },
                    e = rx.recv() => if let Err(RecvError::Closed) = e { return Ok(()) },
                }
            }
            if up.elapsed() >= Duration::from_secs(10) {
                wait = SPAWN_FIRST;
                spawned = None;
            } else if up.elapsed() < SHORT {
                // Turned away (a service stopping): not in a tight loop.
                spectra_core::rt::time::sleep(SHORT).await;
            }
        }
    }
}

#[cfg(test)]
mod tests;

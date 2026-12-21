//! The module loop: serves D-Bus calls, bus events, popup expiry and the
//! debounced history save; idles (DND only) when the server is off.

mod activate;
mod reply;
mod state;

use std::future::Future;
use std::path::PathBuf;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use spectra_core::bus::{Bus, Event};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::{self, error::RecvError};
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::Instant;

use crate::Config;
use crate::policy::dnd::{self, Dnd};
use crate::server::{self, Call, Signals};
use state::State;

/// Always publishes the history settings and DND (DND switches and
/// persists even while the server is off). Disabled: idles without touching
/// D-Bus or the history file. Enabled: loads history, connects to the session
/// bus and serves. A failed connect or a taken name is logged once and the
/// module idles; it never fails the daemon.
pub fn run(
    bus: Bus,
    cfg: Config,
    state_path: PathBuf,
    cache_dir: PathBuf,
) -> impl Future<Output = anyhow::Result<()>> {
    let rx = bus.subscribe();
    async move {
        let dnd = Dnd::load(
            bus.clone(),
            cfg.history.clone(),
            dnd::path_beside(&state_path),
        )
        .with_reply(cfg.reply);
        dnd.publish();
        if !cfg.enable {
            drop(bus);
            return idle(rx, dnd).await;
        }
        let st = State::load(bus, cfg, state_path, cache_dir, dnd);
        let conn = match zbus::Connection::session().await {
            Ok(c) => c,
            Err(e) => {
                eprintln!("notifications: no session bus ({e}); notification server off");
                let dnd = st.dnd.clone();
                drop(st);
                return idle(rx, dnd).await;
            }
        };
        serve_loaded(conn, st, rx).await
    }
}

/// Serves on an existing connection (the test seam: a p2p connection works).
pub async fn serve(
    conn: zbus::Connection,
    bus: Bus,
    rx: broadcast::Receiver<Event>,
    cfg: Config,
    state_path: PathBuf,
    cache_dir: PathBuf,
) -> anyhow::Result<()> {
    let dnd = Dnd::load(
        bus.clone(),
        cfg.history.clone(),
        dnd::path_beside(&state_path),
    )
    .with_reply(cfg.reply);
    dnd.publish();
    let st = State::load(bus, cfg, state_path, cache_dir, dnd);
    serve_loaded(conn, st, rx).await
}

async fn serve_loaded(
    conn: zbus::Connection,
    mut st: State,
    mut rx: broadcast::Receiver<Event>,
) -> anyhow::Result<()> {
    let (tx, mut calls) = mpsc::channel(64);
    match server::claim(&conn, tx, st.reply).await {
        Ok(true) => st.bus.publish(Event::HistoryChanged(st.history.clone())),
        Ok(false) => {
            eprintln!(
                "notifications: {} is owned by another server; notification server off",
                server::NAME
            );
            let dnd = st.dnd.clone();
            drop((conn, st));
            return idle(rx, dnd).await;
        }
        Err(e) => {
            eprintln!(
                "notifications: could not serve {} ({e}); notification server off",
                server::NAME
            );
            let dnd = st.dnd.clone();
            drop((conn, st));
            return idle(rx, dnd).await;
        }
    }
    let sig = Signals::new(&conn)?;
    loop {
        let expiry = st
            .store
            .next_deadline()
            .map(|d| st.start + Duration::from_millis(d));
        let save_at = st.save_at;
        spectra_core::select! {
            call = calls.recv() => match call {
                Some(Call::Notify(inc, reply)) => {
                    let id = st.notify(*inc);
                    let _ = reply.send(id);
                    st.flush(&sig).await;
                }
                Some(Call::Close(id)) => {
                    st.store.app_close(id);
                    st.flush(&sig).await;
                }
                // The interface holds the sender for as long as `conn` lives.
                None => return Ok(()),
            },
            ev = rx.recv() => match ev {
                Ok(ev) => {
                    if !st.on_event(ev, &sig).await {
                        continue;
                    }
                }
                Err(RecvError::Lagged(n)) => {
                    // A missed privacy change must not leak: hide until the next one.
                    st.lagged = true;
                    eprintln!("notifications: bus lagged, skipped {n} events");
                }
                // Unreachable while `st` holds a sender; a pending save is
                // written when `st` drops (abort included).
                Err(RecvError::Closed) => return Ok(()),
            },
            _ = until(expiry) => {
                st.store.expire_due(st.now_ms());
                st.flush(&sig).await;
            }
            _ = until(save_at) => {
                st.save();
                continue;
            }
        }
        st.sync();
    }
}

/// Never resolves without a deadline, so no timer exists while idle.
async fn until(at: Option<Instant>) {
    match at {
        Some(t) => spectra_core::rt::time::sleep_until(t).await,
        None => std::future::pending().await,
    }
}

/// Off (disabled, no bus, name taken): only DND is served.
async fn idle(mut rx: broadcast::Receiver<Event>, mut dnd: Dnd) -> anyhow::Result<()> {
    loop {
        match rx.recv().await {
            Ok(Event::Client(ClientMsg::Dnd { set: change })) => {
                dnd.set(change);
            }
            Ok(Event::Settings { feature, values }) if feature == "notifications" => {
                dnd.hold(spectra_core::reactions::get(&values, "dnd", false));
            }
            Ok(Event::Notice { summary, body }) => eprintln!("spectra: {summary}: {body}"),
            Ok(Event::NoticeActions { summary, body, .. }) => {
                eprintln!("spectra: {summary}: {body}")
            }
            Err(RecvError::Closed) => return Ok(()),
            _ => {}
        }
    }
}

fn unix_now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

#[cfg(test)]
mod tests;

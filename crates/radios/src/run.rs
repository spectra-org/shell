//! The radios loop: rfkill's switches become `state.radios` and airplane
//! mode; the shell's requests (airplane, one radio's block) go back
//! through the port. Pairing is the pairing node's (`pairing/node.rs`).

use std::future::Future;
use std::sync::Arc;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::RadiosInfo;
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;

use crate::Config;
use crate::port::{Backend, Kind, Switch, Update};
use crate::rfkill::{all_soft, block_of, none_soft};

/// Stops the watcher with the loop (a config reload drops it).
struct Abort(JoinHandle<()>);

impl Drop for Abort {
    fn drop(&mut self) {
        self.0.abort();
    }
}

/// `info` after rfkill's switches (`None`: no rfkill). Airplane mode comes
/// on when every radio is soft-blocked (at the start, or by another tool or
/// the RFKill key) and goes off when none is; in between it stays, so one
/// radio turned back on during a flight leaves it on.
pub fn apply(info: &mut RadiosInfo, list: Option<Vec<Switch>>) {
    let Some(list) = list else {
        *info = RadiosInfo::default();
        return;
    };
    info.rfkill = true;
    info.wifi = block_of(&list, Kind::Wlan);
    info.bluetooth = block_of(&list, Kind::Bluetooth);
    if all_soft(&list) {
        info.airplane = true;
    } else if none_soft(&list) {
        info.airplane = false;
    }
}

pub fn run(
    bus: Bus,
    cfg: Config,
    backend: Arc<dyn Backend>,
) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut info = RadiosInfo::default();
        bus.publish(Event::slice(info.clone()));
        if !cfg.enable {
            loop {
                if let Err(RecvError::Closed) = rx.recv().await {
                    return Ok(());
                }
            }
        }
        let (tx, mut updates) = mpsc::unbounded_channel();
        let _watch = Abort(spectra_core::rt::spawn(backend.watch(tx)));
        loop {
            let before = info.clone();
            spectra_core::select! {
                Some(u) = updates.recv() => if let Update::Rfkill(list) = u {
                    apply(&mut info, list);
                },
                ev = rx.recv() => match ev {
                    Ok(Event::Client(m)) => client(&*backend, &mut info, m),
                    Ok(_) => {}
                    Err(RecvError::Lagged(n)) => eprintln!("radios: bus lagged by {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
            }
            if info != before {
                bus.publish(Event::slice(info.clone()));
            }
        }
    }
}

fn spawn_block(backend: &dyn Backend, kind: Option<Kind>, blocked: bool) {
    let job = backend.block(kind, blocked);
    spectra_core::rt::spawn(async move {
        if let Err(e) = job.await {
            eprintln!("radios: rfkill {kind:?} blocked={blocked}: {e}");
        }
    });
}

fn client(backend: &dyn Backend, info: &mut RadiosInfo, m: ClientMsg) {
    match m {
        ClientMsg::Airplane { on } => {
            if !info.rfkill {
                eprintln!("radios: no rfkill; airplane mode ignored");
                return;
            }
            let on = on.unwrap_or(!info.airplane);
            info.airplane = on;
            spawn_block(backend, None, on);
        }
        ClientMsg::RadioBlock { radio, blocked } => match Kind::parse(&radio) {
            Some(k) if info.rfkill => spawn_block(backend, Some(k), blocked),
            Some(_) => eprintln!("radios: no rfkill; {radio} block ignored"),
            None => eprintln!("radios: no radio {radio:?} (wifi or bluetooth)"),
        },
        _ => {}
    }
}

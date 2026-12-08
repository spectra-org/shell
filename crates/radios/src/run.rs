//! The radios loop: rfkill's switches become `state.radios` and airplane
//! mode; the shell's requests (airplane, one radio's block, pairing) go
//! back through the port.

use std::future::Future;
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::RadiosInfo;
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::{Instant, sleep_until};

use crate::Config;
use crate::pairing;
use crate::port::{Backend, Kind, Switch, Update};
use crate::rfkill::{all_soft, block_of, none_soft};

/// How long a failed pairing stays on screen.
const FAILED_FOR: Duration = Duration::from_secs(6);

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
        *info = RadiosInfo {
            pairing: info.pairing.take(),
            ..Default::default()
        };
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
        let _watch = Abort(spectra_core::rt::spawn(backend.watch(tx.clone())));
        let (done_tx, mut done) = mpsc::unbounded_channel::<(String, Result<(), String>)>();
        let mut clear_at: Option<Instant> = None;
        loop {
            let before = info.clone();
            let clear = async {
                match clear_at {
                    Some(t) => sleep_until(t).await,
                    None => std::future::pending().await,
                }
            };
            spectra_core::select! {
                Some(u) = updates.recv() => match u {
                    Update::Rfkill(list) => apply(&mut info, list),
                    Update::Ask(a) => pairing::ask(&mut info.pairing, a),
                },
                Some((device, r)) = done.recv() => {
                    if let Err(e) = &r {
                        eprintln!("radios: pairing failed: {e}");
                    }
                    if pairing::done(&mut info.pairing, &device, r) {
                        clear_at = Some(Instant::now() + FAILED_FOR);
                    }
                }
                () = clear => {
                    clear_at = None;
                    info.pairing = None;
                }
                ev = rx.recv() => match ev {
                    Ok(Event::Client(m)) => {
                        client(&*backend, &mut info, m, &tx, &done_tx, &mut clear_at);
                    }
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

fn client(
    backend: &dyn Backend,
    info: &mut RadiosInfo,
    m: ClientMsg,
    tx: &mpsc::UnboundedSender<Update>,
    done: &mpsc::UnboundedSender<(String, Result<(), String>)>,
    clear_at: &mut Option<Instant>,
) {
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
        ClientMsg::BluetoothPair { device } => {
            if !device.starts_with("/org/bluez/") {
                eprintln!("radios: {device:?} is not a BlueZ device");
                return;
            }
            if !pairing::start(&mut info.pairing, &device) {
                eprintln!("radios: a pairing runs already; {device} waits");
                return;
            }
            *clear_at = None;
            let job = backend.pair(device.clone(), tx.clone());
            let done = done.clone();
            spectra_core::rt::spawn(async move {
                let r = job.await.map_err(|e| format!("{e:#}"));
                let _ = done.send((device, r));
            });
        }
        ClientMsg::BluetoothPairReply { accept } => {
            backend.answer(accept);
            if accept {
                return;
            }
            if let Some(p) = info.pairing.take() {
                let job = backend.cancel(p.device);
                spectra_core::rt::spawn(async move {
                    // Already over (declined at the question) is fine.
                    let _ = job.await;
                });
            }
        }
        _ => {}
    }
}

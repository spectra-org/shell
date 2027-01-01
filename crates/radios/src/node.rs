//! `radios@1` (196) as a daemon node: the rfkill switches through the same
//! port as the feature (`port::Backend`), Wi-Fi's or Bluetooth's block
//! lifted or set on command; airplane mode by the feature's rule
//! (`run::apply`), switched by blocking or lifting every radio.

use std::sync::Arc;

use spectra_contracts::radios::{Command, Radio, State, Which};
use spectra_core::model::RadioBlock;
use spectra_core::rt::sync::mpsc;
use spectra_router::{NodeHandle, Out, Outcome};

use crate::port::{Backend, Kind, Switch, Update};
use crate::rfkill;

const ID: &str = "radios@1";

/// The router's factory for the `radios` node (nodes/radios/node.toml).
pub fn factory() -> spectra_router::Factory {
    Arc::new(|h| Box::pin(run(h, Arc::new(crate::system::System::default()))))
}

fn radio(b: RadioBlock) -> Radio {
    Radio {
        present: b.present,
        soft: b.soft,
        hard: b.hard,
    }
}

/// The contract's state from rfkill's switches (`None`: no /dev/rfkill);
/// `was`: airplane mode before, which stays while some radios are blocked.
pub fn state(list: Option<&[Switch]>, was: bool) -> State {
    match list {
        Some(l) => State {
            rfkill: true,
            wifi: radio(rfkill::block_of(l, Kind::Wlan)),
            bluetooth: radio(rfkill::block_of(l, Kind::Bluetooth)),
            airplane: rfkill::all_soft(l) || (was && !rfkill::none_soft(l)),
        },
        None => State::default(),
    }
}

pub async fn run(h: NodeHandle, backend: Arc<dyn Backend>) -> anyhow::Result<()> {
    let (tx, mut rx) = mpsc::unbounded_channel();
    let watch = Aborts(spectra_core::rt::spawn(backend.watch(tx)));
    let mut watching = true;
    let mut airplane = false;
    let mut rfkill = false;
    loop {
        spectra_core::select! {
            u = rx.recv(), if watching => match u {
                Some(Update::Rfkill(list)) => {
                    let s = state(list.as_deref(), airplane);
                    airplane = s.airplane;
                    rfkill = s.rfkill;
                    h.publish(ID, serde_json::to_value(s)?);
                }
                Some(Update::Ask(_)) => {}
                // No /dev/rfkill (or it broke): the last state stays.
                None => watching = false,
            },
            m = h.next() => match m {
                Some(Out::Command { id, name, args, .. }) => {
                    let outcome = command(&*backend, rfkill, &name, args).await;
                    h.reply(id, outcome);
                }
                Some(_) => {}
                None => break,
            },
        }
    }
    drop(watch);
    Ok(())
}

/// `rfkill`: /dev/rfkill is there (airplane mode needs it).
async fn command(
    backend: &dyn Backend,
    rfkill: bool,
    name: &str,
    args: serde_json::Value,
) -> Outcome {
    let (kind, blocked) = match spectra_router::parse_command::<Command>(name, args) {
        Ok(Command::Block { radio, blocked }) => (
            Some(match radio {
                Which::Wifi => Kind::Wlan,
                Which::Bluetooth => Kind::Bluetooth,
            }),
            blocked,
        ),
        Ok(Command::SetAirplane { .. }) if !rfkill => return Outcome::err("no rfkill"),
        Ok(Command::SetAirplane { on }) => (None, on),
        Err(e) => return Outcome::err(e),
    };
    match backend.block(kind, blocked).await {
        Ok(()) => Outcome::ok(),
        Err(e) => Outcome::err(format!("{e:#}")),
    }
}

/// Aborts the watch with the node.
struct Aborts(spectra_core::rt::JoinHandle<()>);

impl Drop for Aborts {
    fn drop(&mut self) {
        self.0.abort();
    }
}

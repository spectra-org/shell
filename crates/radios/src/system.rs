//! The real adapter of the port: /dev/rfkill and BlueZ. Nothing here may
//! fail the daemon: no rfkill leaves airplane mode out, a failed pairing
//! is reported to the shell.

use spectra_core::rt::BoxFuture;
use spectra_core::rt::sync::mpsc::UnboundedSender;

use crate::bluez::{self, agent::Answer};
use crate::port::{Backend, Kind, Update};
use crate::rfkill;

#[derive(Default)]
pub struct System {
    answer: Answer,
}

impl Backend for System {
    fn watch(&self, tx: UnboundedSender<Update>) -> BoxFuture<'static, ()> {
        Box::pin(async move {
            let mut dev = match rfkill::Device::open() {
                Ok(d) => d,
                Err(e) => {
                    eprintln!(
                        "radios: {}: {e}; no airplane mode",
                        rfkill::path().display()
                    );
                    let _ = tx.send(Update::Rfkill(None));
                    return;
                }
            };
            let mut now = dev.read();
            loop {
                match now {
                    Ok(list) => {
                        if tx.send(Update::Rfkill(Some(list))).is_err() {
                            return;
                        }
                    }
                    Err(e) => {
                        eprintln!("radios: reading rfkill: {e}; no airplane mode");
                        let _ = tx.send(Update::Rfkill(None));
                        return;
                    }
                }
                now = dev.next().await;
            }
        })
    }

    fn block(&self, kind: Option<Kind>, blocked: bool) -> BoxFuture<'static, anyhow::Result<()>> {
        Box::pin(async move { Ok(rfkill::block(kind, blocked)?) })
    }

    fn pair(
        &self,
        device: String,
        tx: UnboundedSender<Update>,
    ) -> BoxFuture<'static, anyhow::Result<()>> {
        Box::pin(bluez::pair(device, tx, self.answer.clone()))
    }

    fn answer(&self, reply: crate::port::Reply) {
        if let Some(tx) = self.answer.lock().unwrap().take() {
            let _ = tx.send(reply);
        }
    }

    fn cancel(&self, device: String) -> BoxFuture<'static, anyhow::Result<()>> {
        Box::pin(bluez::cancel(device))
    }
}

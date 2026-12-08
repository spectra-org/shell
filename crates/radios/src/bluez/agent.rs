//! Spectra's BlueZ agent (org.bluez.Agent1), served only while Spectra
//! pairs a device: BlueZ asks the agent of the connection that called
//! Pair(), so other agents (blueman, bluetoothctl) are left alone.

use std::sync::{Arc, Mutex};

use spectra_core::rt::sync::mpsc::UnboundedSender;
use spectra_core::rt::sync::oneshot;
use zbus::ObjectPath;

use crate::port::{Ask, Update};

pub const PATH: &str = "/org/spectra/agent";

/// The open question's answer slot, shared with `Backend::answer`.
pub type Answer = Arc<Mutex<Option<oneshot::Sender<bool>>>>;

#[derive(Debug, zbus::DBusError)]
#[zbus(prefix = "org.bluez.Error")]
pub enum AgentError {
    #[zbus(error)]
    ZBus(zbus::Error),
    Rejected(String),
    Canceled(String),
}

pub struct Agent {
    pub tx: UnboundedSender<Update>,
    pub answer: Answer,
}

#[zbus::interface(name = "org.bluez.Agent1")]
impl Agent {
    async fn request_confirmation(
        &self,
        device: ObjectPath<'_>,
        passkey: u32,
    ) -> Result<(), AgentError> {
        let (tx, rx) = oneshot::channel();
        *self.answer.lock().unwrap() = Some(tx);
        let _ = self.tx.send(Update::Ask(Ask::Confirm {
            device: device.to_string(),
            passkey,
        }));
        match rx.await {
            Ok(true) => Ok(()),
            Ok(false) => Err(AgentError::Rejected("declined".into())),
            Err(_) => Err(AgentError::Canceled("no answer".into())),
        }
    }

    fn display_passkey(&self, device: ObjectPath<'_>, passkey: u32, _entered: u16) {
        let _ = self.tx.send(Update::Ask(Ask::Display {
            device: device.to_string(),
            passkey,
        }));
    }

    /// Legacy PIN and typed passkeys need a field Spectra doesn't have.
    fn request_pin_code(&self, _device: ObjectPath<'_>) -> Result<String, AgentError> {
        Err(AgentError::Rejected("no PIN entry in Spectra".into()))
    }

    fn request_passkey(&self, _device: ObjectPath<'_>) -> Result<u32, AgentError> {
        Err(AgentError::Rejected("no passkey entry in Spectra".into()))
    }

    fn display_pin_code(&self, device: ObjectPath<'_>, pincode: String) {
        if let Ok(passkey) = pincode.parse() {
            self.display_passkey(device, passkey, 0);
        }
    }

    /// Just-works pairing that Spectra started itself.
    fn request_authorization(&self, _device: ObjectPath<'_>) {}

    fn authorize_service(&self, _device: ObjectPath<'_>, _uuid: String) {}

    fn cancel(&self) {
        self.answer.lock().unwrap().take();
        let _ = self.tx.send(Update::Ask(Ask::Cancel));
    }

    fn release(&self) {}
}

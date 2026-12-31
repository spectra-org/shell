//! Spectra's BlueZ agent (org.bluez.Agent1), served only while Spectra
//! pairs a device: BlueZ asks the agent of the connection that called
//! Pair(), so other agents (blueman, bluetoothctl) are left alone.

use std::sync::{Arc, Mutex};

use spectra_core::rt::sync::mpsc::UnboundedSender;
use spectra_core::rt::sync::oneshot;
use zbus::ObjectPath;

use crate::port::{Ask, Reply, Update};

pub const PATH: &str = "/org/spectra/agent";

/// The open question's answer slot, shared with `Backend::answer`.
pub type Answer = Arc<Mutex<Option<oneshot::Sender<Reply>>>>;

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

impl Agent {
    /// Asks the shell and waits for its answer: the PIN or passkey entered
    /// (empty for a confirmation).
    async fn ask(&self, a: Ask) -> Result<String, AgentError> {
        let (tx, rx) = oneshot::channel();
        *self.answer.lock().unwrap() = Some(tx);
        let _ = self.tx.send(Update::Ask(a));
        match rx.await {
            Ok(Some(pin)) => Ok(pin),
            Ok(None) => Err(AgentError::Rejected("declined".into())),
            Err(_) => Err(AgentError::Canceled("no answer".into())),
        }
    }
}

/// A passkey as BlueZ takes it: up to six digits.
pub fn passkey(s: &str) -> Option<u32> {
    let s = s.trim();
    (!s.is_empty() && s.len() <= 6 && s.bytes().all(|b| b.is_ascii_digit()))
        .then(|| s.parse().ok())
        .flatten()
}

#[zbus::interface(name = "org.bluez.Agent1")]
impl Agent {
    async fn request_confirmation(
        &self,
        device: ObjectPath<'_>,
        passkey: u32,
    ) -> Result<(), AgentError> {
        self.ask(Ask::Confirm {
            device: device.to_string(),
            passkey,
        })
        .await
        .map(|_| ())
    }

    fn display_passkey(&self, device: ObjectPath<'_>, passkey: u32, _entered: u16) {
        let _ = self.tx.send(Update::Ask(Ask::Display {
            device: device.to_string(),
            passkey,
        }));
    }

    /// A legacy device's PIN (1 to 16 characters), entered in the shell.
    async fn request_pin_code(&self, device: ObjectPath<'_>) -> Result<String, AgentError> {
        let pin = self
            .ask(Ask::Pin {
                device: device.to_string(),
            })
            .await?;
        let pin = pin.trim().to_string();
        if pin.is_empty() || pin.len() > 16 {
            return Err(AgentError::Rejected("a PIN has 1 to 16 characters".into()));
        }
        Ok(pin)
    }

    /// The code the device shows, entered in the shell.
    async fn request_passkey(&self, device: ObjectPath<'_>) -> Result<u32, AgentError> {
        let typed = self
            .ask(Ask::Passkey {
                device: device.to_string(),
            })
            .await?;
        passkey(&typed).ok_or_else(|| AgentError::Rejected("a passkey has up to six digits".into()))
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

#[cfg(test)]
mod tests {
    #[test]
    fn passkeys_are_six_digits_at_most() {
        assert_eq!(super::passkey(" 012345 "), Some(12345));
        assert_eq!(super::passkey("1234567"), None);
        assert_eq!(super::passkey("12a"), None);
        assert_eq!(super::passkey(""), None);
    }
}

//! The port the radios loop and nodes read and write through: /dev/rfkill
//! and BlueZ in `crate::system`, a fake in the tests.

use spectra_core::rt::BoxFuture;
use spectra_core::rt::sync::mpsc::UnboundedSender;

pub use crate::rfkill::{Kind, Switch};

/// What BlueZ asks Spectra's agent during a pairing.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Ask {
    /// Numeric comparison: does the device show this code? Answered with
    /// `Backend::answer`.
    Confirm { device: String, passkey: u32 },
    /// Type this code on the device; nothing to answer.
    Display { device: String, passkey: u32 },
    /// Enter the device's PIN (a legacy device): answered with the PIN.
    Pin { device: String },
    /// Enter the six-digit code the device shows: answered with it.
    Passkey { device: String },
    /// BlueZ dropped its question (a timeout on the device's side).
    Cancel,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Update {
    /// Every rfkill switch now (`None`: no /dev/rfkill).
    Rfkill(Option<Vec<Switch>>),
    Ask(Ask),
}

/// The answer to the agent's question: `None` declines; `Some` accepts,
/// with the PIN or passkey entered (empty for a code to confirm).
pub type Reply = Option<String>;

pub trait Backend: Send + Sync + 'static {
    /// Watches rfkill until dropped, sending every change (the first reading too).
    fn watch(&self, tx: UnboundedSender<Update>) -> BoxFuture<'static, ()>;
    /// Soft-blocks (or unblocks) every switch of `kind` (`None`: all).
    fn block(&self, kind: Option<Kind>, blocked: bool) -> BoxFuture<'static, anyhow::Result<()>>;
    /// Pairs `device` (a BlueZ object path) with Spectra's agent; its
    /// questions go to `tx`. Then trusts and connects it.
    fn pair(
        &self,
        device: String,
        tx: UnboundedSender<Update>,
    ) -> BoxFuture<'static, anyhow::Result<()>>;
    /// Answers the agent's open question.
    fn answer(&self, reply: Reply);
    /// Stops a pairing.
    fn cancel(&self, device: String) -> BoxFuture<'static, anyhow::Result<()>>;
}

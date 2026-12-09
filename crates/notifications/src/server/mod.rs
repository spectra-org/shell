//! `org.freedesktop.Notifications` over D-Bus: the interface and the
//! name claim. The interface only forwards calls to the module loop; all
//! state lives there.

mod hints;
mod sender;
mod signals;

use std::collections::HashMap;

use spectra_core::rt::sync::{mpsc, oneshot};
use zbus::fdo::{RequestNameFlags, RequestNameReply};
use zbus::message::Header;
use zbus::object_server::SignalEmitter;
use zbus::{Connection, OwnedVariant, interface};

use crate::store::Incoming;

pub use hints::{BODY_CAP, RawImage, SUMMARY_CAP, incoming};
pub use signals::Signals;

pub const NAME: &str = "org.freedesktop.Notifications";
pub const PATH: &str = "/org/freedesktop/Notifications";
pub const CAPABILITIES: [&str; 4] = ["actions", "body", "icon-static", "persistence"];

/// What `GetCapabilities` answers: `inline-reply` only with
/// `[notifications] reply` (KDE's extension: an `inline-reply` action, the
/// `x-kde-reply-placeholder-text` hint, `NotificationReplied`).
pub fn capabilities(reply: bool) -> Vec<String> {
    let reply = reply.then_some("inline-reply");
    CAPABILITIES
        .iter()
        .copied()
        .chain(reply)
        .map(String::from)
        .collect()
}
pub const SERVER_INFO: (&str, &str, &str, &str) = ("spectra", "spectra", "0.1.0", "1.2");

/// A D-Bus call forwarded to the module loop.
pub enum Call {
    Notify(Box<Incoming>, oneshot::Sender<u32>),
    Close(u32),
}

pub struct Iface {
    tx: mpsc::Sender<Call>,
    reply: bool,
}

fn gone() -> zbus::fdo::Error {
    zbus::fdo::Error::Failed("notification server shutting down".into())
}

#[interface(name = "org.freedesktop.Notifications")]
impl Iface {
    #[allow(clippy::too_many_arguments)]
    async fn notify(
        &self,
        app_name: String,
        replaces_id: u32,
        app_icon: String,
        summary: String,
        body: String,
        actions: Vec<String>,
        hints: HashMap<String, OwnedVariant>,
        expire_timeout: i32,
        #[zbus(header)] header: Header<'_>,
        #[zbus(connection)] conn: &Connection,
    ) -> zbus::fdo::Result<u32> {
        let mut inc = incoming(
            app_name,
            replaces_id,
            app_icon,
            summary,
            body,
            actions,
            &hints,
            expire_timeout,
        );
        inc.pid = sender::pid(conn, &header).await;
        inc.sender = header.sender().map(|s| s.to_string());
        let (tx, rx) = oneshot::channel();
        self.tx
            .send(Call::Notify(Box::new(inc), tx))
            .await
            .map_err(|_| gone())?;
        rx.await.map_err(|_| gone())
    }

    async fn close_notification(&self, id: u32) -> zbus::fdo::Result<()> {
        self.tx.send(Call::Close(id)).await.map_err(|_| gone())
    }

    fn get_capabilities(&self) -> Vec<String> {
        capabilities(self.reply)
    }

    fn get_server_information(&self) -> (String, String, String, String) {
        let (a, b, c, d) = SERVER_INFO;
        (a.into(), b.into(), c.into(), d.into())
    }

    #[zbus(signal)]
    pub async fn notification_closed(
        emitter: &SignalEmitter<'_>,
        id: u32,
        reason: u32,
    ) -> zbus::Result<()>;

    #[zbus(signal)]
    pub async fn action_invoked(
        emitter: &SignalEmitter<'_>,
        id: u32,
        action_key: &str,
    ) -> zbus::Result<()>;

    /// KDE's inline reply; sent only to the notification's sender.
    #[zbus(signal)]
    pub async fn notification_replied(
        emitter: &SignalEmitter<'_>,
        id: u32,
        text: &str,
    ) -> zbus::Result<()>;

    #[zbus(signal)]
    pub async fn activation_token(
        emitter: &SignalEmitter<'_>,
        id: u32,
        activation_token: &str,
    ) -> zbus::Result<()>;
}

/// Serves the interface on `conn` and claims the well-known name.
/// `Ok(false)` = the name is owned by someone else. A taken name is asked
/// for again for up to `CLAIM_RETRY`: on a config reload the old
/// modules' connection may not have let go of it yet.
pub async fn claim(conn: &Connection, tx: mpsc::Sender<Call>, reply: bool) -> zbus::Result<bool> {
    conn.object_server().at(PATH, Iface { tx, reply }).await?;
    let tries = (CLAIM_RETRY.as_millis() / CLAIM_STEP.as_millis()).max(1);
    for i in 0..tries {
        let reply = conn
            .request_name_with_flags(NAME, RequestNameFlags::DO_NOT_QUEUE)
            .await;
        if acquired(reply) {
            return Ok(true);
        }
        if i + 1 < tries {
            spectra_core::rt::time::sleep(CLAIM_STEP).await;
        }
    }
    Ok(false)
}

const CLAIM_RETRY: std::time::Duration = std::time::Duration::from_secs(3);
const CLAIM_STEP: std::time::Duration = std::time::Duration::from_millis(100);

/// The name-taken decision, isolated for tests.
pub fn acquired(reply: zbus::Result<RequestNameReply>) -> bool {
    matches!(
        reply,
        Ok(RequestNameReply::PrimaryOwner | RequestNameReply::AlreadyOwner)
    )
}

#[cfg(test)]
mod tests;

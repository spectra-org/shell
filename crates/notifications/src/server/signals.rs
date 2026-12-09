//! `NotificationClosed`, `ActionInvoked` and `ActivationToken` for the
//! module loop.

use zbus::Connection;
use zbus::object_server::SignalEmitter;

use super::{Iface, PATH};

/// Emits signals for the loop; failures are logged, never fatal.
pub struct Signals {
    emitter: SignalEmitter<'static>,
}

impl Signals {
    pub fn new(conn: &Connection) -> zbus::Result<Self> {
        Ok(Self {
            emitter: SignalEmitter::new(conn, PATH)?.into_owned(),
        })
    }

    pub async fn closed(&self, id: u32, reason: u32) {
        if let Err(e) = Iface::notification_closed(&self.emitter, id, reason).await {
            eprintln!("notifications: NotificationClosed({id}) failed: {e}");
        }
    }

    pub async fn invoked(&self, id: u32, key: &str) {
        if let Err(e) = Iface::action_invoked(&self.emitter, id, key).await {
            eprintln!("notifications: ActionInvoked({id}) failed: {e}");
        }
    }

    /// KDE's inline reply, as Plasma sends it: only to the sender's unique
    /// name (`to`), so no other client on the bus reads the text; without
    /// one (peer-to-peer) to the one peer. Failures never carry the text.
    pub async fn replied(&self, id: u32, text: &str, to: Option<&str>) {
        let emitter = match to.map(zbus::names::BusName::try_from) {
            Some(Ok(name)) => self.emitter.clone().set_destination(name),
            Some(Err(_)) => return,
            None => self.emitter.clone(),
        };
        if let Err(e) = Iface::notification_replied(&emitter, id, text).await {
            eprintln!("notifications: NotificationReplied({id}) failed: {e}");
        }
    }

    /// Spec 1.2: sent right before `ActionInvoked` so the app may raise
    /// itself with it.
    pub async fn token(&self, id: u32, token: &str) {
        if let Err(e) = Iface::activation_token(&self.emitter, id, token).await {
            eprintln!("notifications: ActivationToken({id}) failed: {e}");
        }
    }
}

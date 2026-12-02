//! `rules_explain` (127): asks the reactions engine over the bus.

use spectra_core::bus::{Bus, Event};
use spectra_core::protocol::{ClientMsg, ServerMsg};
use spectra_core::rt::sync::broadcast::error::RecvError;

static PRIVACY_IDS: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(1);

/// `privacy_override` (130): the engine answers with what a share hides
/// now; waits up to 2 s.
pub(super) async fn privacy(
    bus: &Bus,
    op: spectra_core::protocol::PrivacyOp,
    mut items: Vec<String>,
    source: Option<String>,
) -> ServerMsg {
    items.truncate(16);
    items.retain(|i| !i.is_empty() && i.len() <= 32);
    let source = match source.as_deref() {
        Some(s @ ("card" | "key" | "cli")) => s.to_string(),
        _ => "cli".to_string(),
    };
    let id = PRIVACY_IDS.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
    let mut rx = bus.subscribe();
    bus.publish(Event::PrivacyRequest {
        id,
        op,
        items,
        source,
    });
    let wait = async {
        loop {
            match rx.recv().await {
                Ok(Event::PrivacyReply { id: got, reply }) if got == id => return Some(reply),
                Ok(_) | Err(RecvError::Lagged(_)) => {}
                Err(RecvError::Closed) => return None,
            }
        }
    };
    match spectra_core::rt::time::timeout(std::time::Duration::from_secs(2), wait).await {
        Ok(Some(v)) => ServerMsg::Privacy(v),
        _ => ServerMsg::Error {
            message: "the reactions engine did not answer".into(),
        },
    }
}

/// Waits up to 2 s for the engine's answer.
pub(super) async fn explain(bus: &Bus) -> ServerMsg {
    let mut rx = bus.subscribe();
    bus.publish(Event::Client(ClientMsg::RulesExplain));
    let wait = async {
        loop {
            match rx.recv().await {
                Ok(Event::RulesExplained(v)) => return Some(v),
                Ok(_) | Err(RecvError::Lagged(_)) => {}
                Err(RecvError::Closed) => return None,
            }
        }
    };
    match spectra_core::rt::time::timeout(std::time::Duration::from_secs(2), wait).await {
        Ok(Some(v)) => ServerMsg::Rules(v),
        _ => ServerMsg::Error {
            message: "the reactions engine did not answer".into(),
        },
    }
}

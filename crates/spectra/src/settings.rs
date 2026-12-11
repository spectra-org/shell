//! The settings window's opener (178): `spectra settings [page]` and the
//! launcher rows ask, `state.settings` tells the shell. The window and its
//! pages are the shell's; nothing else of it passes the daemon.

use spectra_core::bus::{Bus, Event};
use spectra_core::model::SettingsOpen;
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;

/// Runs until the bus closes; subscribed at the call.
pub fn run(bus: Bus) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut s = SettingsOpen::default();
        // In the first state, so the shell knows the count before an ask.
        bus.publish(Event::slice(s.clone()));
        loop {
            match rx.recv().await {
                Ok(Event::Client(ClientMsg::Settings { page })) => {
                    s.ask(page);
                    bus.publish(Event::slice(s.clone()));
                }
                Ok(_) => {}
                Err(RecvError::Lagged(n)) => eprintln!("settings: bus lagged, skipped {n} events"),
                Err(RecvError::Closed) => return Ok(()),
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[spectra_core::rt::test]
    async fn an_ask_is_published() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let task = spectra_core::rt::spawn(run(bus.clone()));
        bus.publish(Event::Client(ClientMsg::Settings {
            page: Some("about".into()),
        }));
        let first = loop {
            if let Event::Slice(sl) = rx.recv().await.unwrap() {
                break sl;
            }
        };
        assert_eq!(first.get::<SettingsOpen>(), Some(&SettingsOpen::default()));
        let got = loop {
            if let Event::Slice(sl) = rx.recv().await.unwrap() {
                break sl;
            }
        };
        assert_eq!(
            got.get::<SettingsOpen>(),
            Some(&SettingsOpen {
                open: 1,
                page: Some("about".into())
            })
        );
        task.abort();
    }
}

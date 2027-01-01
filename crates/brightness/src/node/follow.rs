//! The module's state from its bus events.

use spectra_contracts::brightness::{Keyboard, Screen, State};
use spectra_core::bus::Bus;
use spectra_core::model::{BrightnessMap, KbdBacklight};
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::watch;

/// The module's last state, kept from now on.
pub fn follow(bus: &Bus) -> watch::Receiver<State> {
    let mut rx = bus.subscribe();
    let (tx, seen) = watch::channel(State::default());
    spectra_core::rt::spawn(async move {
        loop {
            let ev = match rx.recv().await {
                Ok(e) => e,
                Err(RecvError::Lagged(_)) => continue,
                Err(RecvError::Closed) => return,
            };
            if let Some(map) = ev.part::<BrightnessMap>() {
                let monitors = map
                    .iter()
                    .map(|(name, &percent)| Screen {
                        name: name.clone(),
                        percent,
                    })
                    .collect();
                tx.send_modify(|s| s.monitors = monitors);
            } else if let Some(&KbdBacklight { level, max }) = ev.part() {
                tx.send_modify(|s| s.keyboard = Keyboard { level, max });
            }
            if tx.is_closed() {
                return;
            }
        }
    });
    seen
}

//! Whether xdg-desktop-portal-hyprland still streams.
//!
//! Hyprland says "stopped" for a share that sent no frame for 500 ms, so a
//! stop alone never ends a share: after every stop this counts xdph's
//! PipeWire streams, and again every second while any is left until the
//! next start (only while a stop waits; a share sending frames or no stream
//! left costs nothing) and publishes
//! `ShareStreams`. The count is taken from the full `pw-dump` (client and
//! node props): node names alone don't reliably say xdph.

pub mod pw_dump;

use std::future::Future;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::time::Instant;

use crate::debug;

/// How often the count is taken again while sharing after a stop.
const EVERY: Duration = Duration::from_secs(1);

/// Runs `pw-dump` (the adapter).
pub fn watch(bus: Bus) -> impl Future<Output = anyhow::Result<()>> {
    watch_with(bus, pw_dump::probe)
}

/// The watcher with any probe (the port: `None` = no count).
pub fn watch_with<F, Fut>(bus: Bus, mut probe: F) -> impl Future<Output = anyhow::Result<()>>
where
    F: FnMut() -> Fut,
    Fut: Future<Output = Option<u32>>,
{
    let mut rx = bus.subscribe();
    async move {
        // A first count, so a stop knows to wait for the next one. None:
        // no pw-dump, stops end shares at once.
        let mut working = match probe().await {
            Some(n) => {
                publish(&bus, n);
                true
            }
            None => {
                eprintln!(
                    "sharing: pw-dump gave no answer; a still shared screen may end the share"
                );
                false
            }
        };
        let mut next: Option<Instant> = None;
        loop {
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::Screencast { on: false, .. }) => {
                        let left = count(&bus, &mut probe, working).await;
                        working = left.is_some();
                        next = again(left);
                    }
                    // Frames again: nothing waits (a real end sends a stop).
                    Ok(Event::Screencast { on: true, .. }) => next = None,
                    Ok(Event::SharingChanged(None)) => next = None,
                    Ok(_) => {}
                    Err(RecvError::Lagged(_)) => {}
                    Err(RecvError::Closed) => return Ok(()),
                },
                _ = until(next) => {
                    let left = count(&bus, &mut probe, working).await;
                    working = left.is_some();
                    next = again(left);
                }
            }
        }
    }
}

/// The next count while streams are left; with none left nothing waits
/// (a stop after that counts again).
fn again(left: Option<u32>) -> Option<Instant> {
    left.is_some_and(|n| n > 0).then(|| Instant::now() + EVERY)
}

/// Takes a count and publishes it; a failed one after working ones counts
/// as none left (the share may end). `None`: no count.
async fn count<F, Fut>(bus: &Bus, probe: &mut F, working: bool) -> Option<u32>
where
    F: FnMut() -> Fut,
    Fut: Future<Output = Option<u32>>,
{
    let n = probe().await;
    match n {
        Some(n) => publish(bus, n),
        None if working => publish(bus, 0),
        None => {}
    }
    n
}

fn publish(bus: &Bus, n: u32) {
    debug::log(&format!("portal streams (pw-dump): {n}"));
    bus.publish(Event::ShareStreams(n));
}

async fn until(at: Option<Instant>) {
    match at {
        Some(t) => spectra_core::rt::time::sleep_until(t).await,
        None => std::future::pending().await,
    }
}

#[cfg(test)]
mod tests;

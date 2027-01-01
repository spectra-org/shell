//! The bar's weather item (indicator@1) as a daemon node (198), beside the
//! module that fetches the weather: it follows the module's state on the bus.

mod item;

use std::sync::Arc;

use spectra_contracts::indicator;
use spectra_core::bus::Bus;
use spectra_core::model::WeatherInfo;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::watch;
use spectra_router::NodeHandle;

pub use item::{degrees, glyph, items};

const INDICATOR: &str = "indicator@1";

/// The router's factory for the `weather` node (nodes/weather/node.toml).
/// Call it before the modules start: the bus does not replay, and the node
/// may be started much later.
pub fn factory(bus: Bus) -> spectra_router::Factory {
    let seen = follow(&bus);
    Arc::new(move |h| Box::pin(run(h, seen.clone())))
}

/// The module's last state, kept from now on.
fn follow(bus: &Bus) -> watch::Receiver<WeatherInfo> {
    let mut rx = bus.subscribe();
    let (tx, seen) = watch::channel(WeatherInfo::default());
    spectra_core::rt::spawn(async move {
        loop {
            let ev = match rx.recv().await {
                Ok(e) => e,
                Err(RecvError::Lagged(_)) => continue,
                Err(RecvError::Closed) => return,
            };
            if let Some(w) = ev.part::<WeatherInfo>() {
                tx.send_if_modified(|s| {
                    let changed = s != w;
                    if changed {
                        *s = w.clone();
                    }
                    changed
                });
            }
            if tx.is_closed() {
                return;
            }
        }
    });
    seen
}

fn publish(h: &NodeHandle, w: &WeatherInfo) -> anyhow::Result<()> {
    let items = items(w);
    h.publish(INDICATOR, serde_json::to_value(indicator::State { items })?);
    Ok(())
}

async fn run(h: NodeHandle, mut seen: watch::Receiver<WeatherInfo>) -> anyhow::Result<()> {
    publish(&h, &seen.borrow_and_update().clone())?;
    let mut following = true;
    loop {
        spectra_core::select! {
            r = seen.changed(), if following => match r {
                Ok(()) => publish(&h, &seen.borrow_and_update().clone())?,
                // The daemon is stopping: the last state stays.
                Err(_) => following = false,
            },
            m = h.next() => match m {
                // The item has no actions: every command is refused.
                Some(spectra_router::Out::Command { id, name, .. }) => {
                    h.reply(id, spectra_router::Outcome::err(format!("{name}: the weather item has no actions")));
                }
                Some(_) => {}
                None => return Ok(()),
            },
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::bus::Event;

    fn indicator() -> spectra_contracts::Entry {
        spectra_contracts::all()
            .into_iter()
            .find(|e| e.spec.id.to_string() == INDICATOR)
            .unwrap()
    }

    #[spectra_core::rt::test]
    async fn passes_the_suite_and_follows_the_bus() {
        let bus = Bus::new();
        let f = factory(bus.clone());
        let w = WeatherInfo {
            current: serde_json::from_value(serde_json::json!({
                "condition": "rain", "is_day": true, "temp": 3.2, "feels_like": 1.0,
                "humidity": 90, "wind": 10.0, "high": null, "low": null, "updated": 0
            }))
            .unwrap(),
            ..WeatherInfo::default()
        };
        bus.publish(Event::slice(w));
        spectra_core::rt::time::sleep(std::time::Duration::from_millis(50)).await;
        spectra_contracts::suite::check(&indicator(), f)
            .await
            .unwrap();
    }
}

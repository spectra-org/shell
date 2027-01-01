//! The bar's weather item (indicator@1) as a daemon node (198), beside the
//! module that fetches the weather: it follows the module's state on the bus.

mod item;

use spectra_contracts::indicator;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::WeatherInfo;
use spectra_router::{Mirror, NodeHandle};

pub use item::{degrees, glyph, items};

const INDICATOR: &str = "indicator@1";

/// The router's factory for the `weather` node (nodes/weather/node.toml);
/// call it before the modules start.
pub fn factory(bus: Bus) -> spectra_router::Factory {
    spectra_router::mirror::<Node>(bus)
}

#[derive(Default)]
struct Node;

impl Mirror for Node {
    type State = WeatherInfo;

    fn follow(s: &mut WeatherInfo, ev: &Event) -> bool {
        match ev.part::<WeatherInfo>() {
            Some(w) if s != w => {
                *s = w.clone();
                true
            }
            _ => false,
        }
    }

    fn publish(&mut self, h: &NodeHandle, w: &WeatherInfo) -> anyhow::Result<()> {
        let items = items(w);
        h.publish(INDICATOR, serde_json::to_value(indicator::State { items })?);
        Ok(())
    }

    /// The item has no actions: every command is refused.
    fn command(
        &self,
        _: &WeatherInfo,
        _: &str,
        name: &str,
        _: serde_json::Value,
    ) -> Result<Event, String> {
        Err(format!("{name}: the weather item has no actions"))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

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
        spectra_contracts_test::suite::check(&spectra_contracts::get(INDICATOR), f)
            .await
            .unwrap();
    }
}

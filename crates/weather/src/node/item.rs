//! The bar's weather item (indicator@1) from the module's state.

use spectra_contracts::indicator::{Item, Tone};
use spectra_core::model::{WeatherCondition, WeatherInfo};

/// The Material Symbols glyph for a condition; clear has a night one.
pub fn glyph(c: WeatherCondition, is_day: bool) -> &'static str {
    match c {
        WeatherCondition::Clear if is_day => "clear_day",
        WeatherCondition::Clear => "clear_night",
        WeatherCondition::Cloudy => "cloud",
        WeatherCondition::Fog => "foggy",
        WeatherCondition::Rain => "rainy",
        WeatherCondition::Snow => "cloudy_snowing",
        WeatherCondition::Storm => "thunderstorm",
    }
}

/// `8°`: rounded half up, like the widgets' JavaScript.
pub fn degrees(t: f64) -> String {
    format!("{}°", (t + 0.5).floor() as i64)
}

/// The weather item: shown while on, not hidden by a mode, with data.
/// Old data (stale) is dimmed.
pub fn items(w: &WeatherInfo) -> Vec<Item> {
    let Some(c) = w.current.as_ref().filter(|_| w.enable && !w.hidden) else {
        return Vec::new();
    };
    let label = degrees(c.temp);
    vec![Item {
        id: "weather".into(),
        icon: glyph(c.condition, c.is_day).into(),
        tooltip: format!("Weather {label}"),
        label,
        tone: if w.stale { Tone::Off } else { Tone::Normal },
        look: "value".into(),
        ..Item::default()
    }]
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::WeatherCurrent;

    fn info(temp: f64, stale: bool) -> WeatherInfo {
        WeatherInfo {
            current: Some(WeatherCurrent {
                condition: WeatherCondition::Cloudy,
                is_day: true,
                temp,
                feels_like: 0.0,
                humidity: 0,
                wind: 0.0,
                high: None,
                low: None,
                updated: 0,
            }),
            stale,
            ..WeatherInfo::default()
        }
    }

    /// The `weather` fake is what the node says for the gallery's weather.
    #[test]
    fn the_fake_is_the_nodes_item() {
        let fake: serde_json::Value = serde_json::from_str(include_str!(
            "../../../../contracts/indicator/fakes/weather.json"
        ))
        .unwrap();
        let items = serde_json::to_value(items(&info(8.4, false))).unwrap();
        assert_eq!(fake["state"]["items"], items);
    }

    #[test]
    fn rounds_half_up_and_dims_when_stale() {
        assert_eq!(degrees(8.5), "9°");
        assert_eq!(degrees(-2.5), "-2°");
        assert_eq!(degrees(-2.6), "-3°");
        assert_eq!(items(&info(1.0, true))[0].tone, Tone::Off);
        assert_eq!(glyph(WeatherCondition::Clear, false), "clear_night");
    }

    #[test]
    fn none_while_off_hidden_or_without_data() {
        let mut w = info(3.0, false);
        w.hidden = true;
        assert!(items(&w).is_empty());
        w.hidden = false;
        w.enable = false;
        assert!(items(&w).is_empty());
        assert!(items(&WeatherInfo::default()).is_empty());
    }
}

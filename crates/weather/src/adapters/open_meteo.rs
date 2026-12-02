//! Open-Meteo: forecast and geocoding.

use percent_encoding::{NON_ALPHANUMERIC, utf8_percent_encode};
use serde::Deserialize;
use spectra_core::model::WeatherCondition;

use super::{clean_name, valid_coords};
use crate::http::Http;
use crate::model::{Current, Day, Hour, Location, Report};
use crate::provider::{BoxFuture, ProviderError, WeatherProvider};

const CREDIT: &str = "Weather data by Open-Meteo.com (CC BY 4.0)";

pub(super) struct OpenMeteo {
    http: Http,
}

impl OpenMeteo {
    pub(super) fn new(http: Http) -> Self {
        Self { http }
    }
}

fn forecast_url(lat: f64, lon: f64) -> String {
    format!(
        "https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m&hourly=weather_code,temperature_2m,precipitation_probability&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset&timezone=auto&forecast_days=7"
    )
}

fn geocode_url(name: &str) -> String {
    format!(
        "https://geocoding-api.open-meteo.com/v1/search?name={}&count=1",
        utf8_percent_encode(name, NON_ALPHANUMERIC)
    )
}

fn condition(code: i64) -> WeatherCondition {
    match code {
        0 | 1 => WeatherCondition::Clear,
        2 | 3 => WeatherCondition::Cloudy,
        45 | 48 => WeatherCondition::Fog,
        51..=67 | 80..=82 => WeatherCondition::Rain,
        71..=77 | 85 | 86 => WeatherCondition::Snow,
        95..=99 => WeatherCondition::Storm,
        _ => WeatherCondition::Cloudy,
    }
}

#[derive(Deserialize)]
struct ForecastAnswer {
    current: Option<RawCurrent>,
    hourly: Option<RawHourly>,
    daily: Option<RawDaily>,
}

#[derive(Deserialize)]
struct RawCurrent {
    time: Option<String>,
    temperature_2m: Option<f64>,
    relative_humidity_2m: Option<f64>,
    apparent_temperature: Option<f64>,
    is_day: Option<f64>,
    weather_code: Option<f64>,
    wind_speed_10m: Option<f64>,
}

#[derive(Deserialize, Default)]
struct RawHourly {
    #[serde(default)]
    time: Vec<Option<String>>,
    #[serde(default)]
    weather_code: Vec<Option<f64>>,
    #[serde(default)]
    temperature_2m: Vec<Option<f64>>,
    #[serde(default)]
    precipitation_probability: Vec<Option<f64>>,
}

#[derive(Deserialize, Default)]
struct RawDaily {
    #[serde(default)]
    time: Vec<Option<String>>,
    #[serde(default)]
    weather_code: Vec<Option<f64>>,
    #[serde(default)]
    temperature_2m_max: Vec<Option<f64>>,
    #[serde(default)]
    temperature_2m_min: Vec<Option<f64>>,
    #[serde(default)]
    sunrise: Vec<Option<String>>,
    #[serde(default)]
    sunset: Vec<Option<String>>,
}

fn at<T: Clone>(list: &[Option<T>], i: usize) -> Option<T> {
    list.get(i).cloned().flatten()
}

fn code_condition(code: Option<f64>) -> WeatherCondition {
    code.filter(|c| c.is_finite())
        .map_or(WeatherCondition::Cloudy, |c| condition(c as i64))
}

fn bad(why: &str) -> ProviderError {
    ProviderError::Failed(format!("unexpected forecast answer: {why}"))
}

fn parse_report(body: &str) -> Result<Report, ProviderError> {
    let answer: ForecastAnswer = serde_json::from_str(body).map_err(|_| bad("invalid JSON"))?;
    let raw = answer.current.ok_or_else(|| bad("no current conditions"))?;
    let finite = |v: Option<f64>| v.filter(|v| v.is_finite());
    let missing = || bad("incomplete current conditions");
    let current = Current {
        condition: code_condition(Some(finite(raw.weather_code).ok_or_else(missing)?)),
        is_day: finite(raw.is_day).ok_or_else(missing)? != 0.0,
        temp_c: finite(raw.temperature_2m).ok_or_else(missing)?,
        feels_like_c: finite(raw.apparent_temperature).ok_or_else(missing)?,
        humidity: finite(raw.relative_humidity_2m)
            .ok_or_else(missing)?
            .round()
            .clamp(0.0, 100.0) as u8,
        wind_kmh: finite(raw.wind_speed_10m).ok_or_else(missing)?,
    };

    // Start at the current hour ("…T14:15" -> "…T14:00"); times sort as text.
    let from = raw
        .time
        .as_deref()
        .and_then(|t| t.get(..13))
        .map(|h| format!("{h}:00"));
    let h = answer.hourly.unwrap_or_default();
    let hourly = (0..h.time.len())
        .filter_map(|i| {
            let time = at(&h.time, i)?;
            if from.as_ref().is_some_and(|f| time < *f) {
                return None;
            }
            Some(Hour {
                condition: code_condition(at(&h.weather_code, i)),
                temp_c: at(&h.temperature_2m, i).filter(|t| t.is_finite())?,
                precip: at(&h.precipitation_probability, i)
                    .filter(|p| p.is_finite())
                    .map(|p| p.round().clamp(0.0, 100.0) as u8),
                time,
            })
        })
        .take(24)
        .collect();

    let d = answer.daily.unwrap_or_default();
    let daily = (0..d.time.len())
        .filter_map(|i| {
            Some(Day {
                date: at(&d.time, i)?,
                condition: code_condition(at(&d.weather_code, i)),
                high_c: at(&d.temperature_2m_max, i).filter(|t| t.is_finite()),
                low_c: at(&d.temperature_2m_min, i).filter(|t| t.is_finite()),
                sunrise: at(&d.sunrise, i),
                sunset: at(&d.sunset, i),
            })
        })
        .collect();

    Ok(Report {
        current,
        hourly,
        daily,
    })
}

#[derive(Deserialize)]
struct GeocodeAnswer {
    results: Option<Vec<GeocodeResult>>,
}

#[derive(Deserialize)]
struct GeocodeResult {
    name: Option<String>,
    latitude: Option<f64>,
    longitude: Option<f64>,
}

fn parse_geocode(body: &str) -> Result<Location, ProviderError> {
    let answer: GeocodeAnswer = serde_json::from_str(body)
        .map_err(|_| ProviderError::Failed("unexpected geocoding answer".into()))?;
    let first = answer
        .results
        .and_then(|r| r.into_iter().next())
        .ok_or(ProviderError::NotFound)?;
    match (first.latitude, first.longitude) {
        (Some(lat), Some(lon)) if valid_coords(lat, lon) => Ok(Location {
            lat,
            lon,
            name: clean_name(first.name),
        }),
        _ => Err(ProviderError::Failed("unexpected geocoding answer".into())),
    }
}

impl WeatherProvider for OpenMeteo {
    fn fetch<'a>(&'a self, at: &'a Location) -> BoxFuture<'a, Result<Report, ProviderError>> {
        Box::pin(async move {
            if !valid_coords(at.lat, at.lon) {
                return Err(ProviderError::Failed("invalid coordinates".into()));
            }
            let body = (self.http)(forecast_url(at.lat, at.lon))
                .await
                .map_err(ProviderError::Failed)?;
            parse_report(&body)
        })
    }

    fn geocode<'a>(&'a self, query: &'a str) -> BoxFuture<'a, Result<Location, ProviderError>> {
        Box::pin(async move {
            let body = (self.http)(geocode_url(query))
                .await
                .map_err(ProviderError::Failed)?;
            parse_geocode(&body)
        })
    }

    fn credit(&self) -> &'static str {
        CREDIT
    }
}

#[cfg(test)]
mod tests {
    use std::sync::{Arc, Mutex};

    use super::*;

    fn fake(body: Result<String, &'static str>) -> (Http, Arc<Mutex<Vec<String>>>) {
        let urls = Arc::new(Mutex::new(Vec::new()));
        let seen = urls.clone();
        let http: Http = Arc::new(move |url| {
            seen.lock().unwrap().push(url);
            let body = body.clone();
            Box::pin(async move { body.map_err(str::to_string) })
        });
        (http, urls)
    }

    fn here() -> Location {
        Location {
            lat: 48.2,
            lon: 16.4,
            name: None,
        }
    }

    /// Times, codes, temperatures, precipitation (only the 14:00 hour has one).
    fn hours(n: usize) -> (String, String, String, String) {
        let times: Vec<String> = (0..n)
            .map(|i| format!("2026-11-{:02}T{:02}:00", 3 + i / 24, i % 24))
            .collect();
        let codes: Vec<i64> = (0..n).map(|_| 61).collect();
        let temps: Vec<f64> = (0..n).map(|i| i as f64).collect();
        let precip: Vec<Option<u8>> = (0..n).map(|i| (i == 14).then_some(40)).collect();
        (
            serde_json::to_string(&times).unwrap(),
            serde_json::to_string(&codes).unwrap(),
            serde_json::to_string(&temps).unwrap(),
            serde_json::to_string(&precip).unwrap(),
        )
    }

    fn full(n: usize) -> String {
        let (t, c, d, p) = hours(n);
        format!(
            r#"{{"current":{{"time":"2026-11-03T14:15","temperature_2m":12.3,"relative_humidity_2m":81,
"apparent_temperature":10.1,"is_day":1,"weather_code":61,"wind_speed_10m":14.0}},
"hourly":{{"time":{t},"weather_code":{c},"temperature_2m":{d},"precipitation_probability":{p}}},
"daily":{{"time":["2026-11-03"],"weather_code":[3],"temperature_2m_max":[14.2],"temperature_2m_min":[8.9],
"sunrise":["2026-11-03T06:55"],"sunset":["2026-11-03T16:42"]}}}}"#
        )
    }

    async fn report(body: String) -> Result<Report, ProviderError> {
        let (http, _) = fake(Ok(body));
        OpenMeteo::new(http).fetch(&here()).await
    }

    #[spectra_core::rt::test]
    async fn open_meteo_parses_report() {
        let r = report(full(48)).await.unwrap();
        assert_eq!(r.current.condition, WeatherCondition::Rain);
        assert!(r.current.is_day);
        assert_eq!(r.current.temp_c, 12.3);
        assert_eq!(r.current.feels_like_c, 10.1);
        assert_eq!(r.current.humidity, 81);
        assert_eq!(r.current.wind_kmh, 14.0);
        assert_eq!(r.hourly[0].time, "2026-11-03T14:00");
        assert_eq!(r.hourly[0].temp_c, 14.0);
        assert_eq!(r.hourly[0].precip, Some(40));
        assert_eq!(r.hourly[1].precip, None);
        assert_eq!(r.daily.len(), 1);
        let d = &r.daily[0];
        assert_eq!(d.date, "2026-11-03");
        assert_eq!(d.condition, WeatherCondition::Cloudy);
        assert_eq!(d.high_c, Some(14.2));
        assert_eq!(d.low_c, Some(8.9));
        assert_eq!(d.sunrise.as_deref(), Some("2026-11-03T06:55"));
        assert_eq!(d.sunset.as_deref(), Some("2026-11-03T16:42"));
    }

    #[spectra_core::rt::test]
    async fn hourly_starts_at_current_hour_and_caps_at_24() {
        let r = report(full(48)).await.unwrap();
        assert_eq!(r.hourly.len(), 24);
        assert_eq!(r.hourly[0].time, "2026-11-03T14:00");
        assert_eq!(r.hourly[23].time, "2026-11-04T13:00");
    }

    #[test]
    fn codes_map_to_conditions() {
        use WeatherCondition::*;
        let table: &[(i64, WeatherCondition)] = &[
            (0, Clear),
            (1, Clear),
            (2, Cloudy),
            (3, Cloudy),
            (45, Fog),
            (48, Fog),
            (51, Rain),
            (61, Rain),
            (66, Rain),
            (67, Rain),
            (71, Snow),
            (75, Snow),
            (77, Snow),
            (80, Rain),
            (82, Rain),
            (85, Snow),
            (86, Snow),
            (95, Storm),
            (96, Storm),
            (99, Storm),
            (1000, Cloudy),
            (-1, Cloudy),
            (50, Cloudy),
            (68, Cloudy),
            (78, Cloudy),
            (83, Cloudy),
        ];
        for (code, want) in table {
            assert_eq!(condition(*code), *want, "code {code}");
        }
    }

    #[spectra_core::rt::test]
    async fn partial_response_keeps_gaps() {
        let r = report(
            r#"{"current":{"time":"2026-11-03T14:15","temperature_2m":1.0,"relative_humidity_2m":50,
"apparent_temperature":0.0,"is_day":0,"weather_code":0,"wind_speed_10m":3.0}}"#
                .into(),
        )
        .await
        .unwrap();
        assert!(r.hourly.is_empty() && r.daily.is_empty());
        assert!(!r.current.is_day);

        let r =
            report(full(48).replace(r#""sunrise":["2026-11-03T06:55"]"#, r#""sunrise":[null]"#))
                .await
                .unwrap();
        assert_eq!(r.daily[0].sunrise, None);
        assert_eq!(r.hourly[1].precip, None);

        // A list shorter than `time` leaves the rest empty.
        let (.., precip) = hours(48);
        let r = report(full(48).replace(&precip, "[40,null]"))
            .await
            .unwrap();
        assert_eq!(r.hourly.len(), 24);
        assert_eq!(r.hourly[0].precip, None);
    }

    #[spectra_core::rt::test]
    async fn missing_current_is_error() {
        assert!(matches!(
            report(r#"{"hourly":{}}"#.into()).await,
            Err(ProviderError::Failed(_))
        ));
        assert!(matches!(
            report("not json".into()).await,
            Err(ProviderError::Failed(_))
        ));
    }

    #[spectra_core::rt::test]
    async fn forecast_url_is_exact() {
        let (http, urls) = fake(Ok(full(48)));
        OpenMeteo::new(http).fetch(&here()).await.unwrap();
        assert_eq!(
            urls.lock().unwrap()[0],
            "https://api.open-meteo.com/v1/forecast?latitude=48.2&longitude=16.4&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m&hourly=weather_code,temperature_2m,precipitation_probability&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset&timezone=auto&forecast_days=7"
        );
    }

    #[spectra_core::rt::test]
    async fn geocode_encodes_name() {
        let (http, urls) = fake(Ok(
            r#"{"results":[{"name":"São Paulo","latitude":-23.55,"longitude":-46.63}]}"#.into(),
        ));
        let got = OpenMeteo::new(http)
            .geocode("São Paulo & Co")
            .await
            .unwrap();
        assert_eq!(
            urls.lock().unwrap()[0],
            "https://geocoding-api.open-meteo.com/v1/search?name=S%C3%A3o%20Paulo%20%26%20Co&count=1"
        );
        assert_eq!(
            got,
            Location {
                lat: -23.55,
                lon: -46.63,
                name: Some("São Paulo".into())
            }
        );
    }

    #[test]
    fn long_geocoded_name_is_capped() {
        let name = "é".repeat(200);
        let body = format!(r#"{{"results":[{{"name":"{name}","latitude":1.0,"longitude":2.0}}]}}"#);
        let got = parse_geocode(&body).unwrap().name.unwrap();
        assert_eq!(got.chars().count(), 128);
    }

    #[spectra_core::rt::test]
    async fn geocode_no_results_is_not_found() {
        for body in [r#"{"generationtime_ms":0.5}"#, r#"{"results":[]}"#] {
            let (http, _) = fake(Ok(body.into()));
            assert_eq!(
                OpenMeteo::new(http).geocode("Nowhere").await,
                Err(ProviderError::NotFound)
            );
        }
    }

    #[spectra_core::rt::test]
    async fn http_error_is_failed() {
        let (http, _) = fake(Err("network error"));
        let p = OpenMeteo::new(http);
        assert!(matches!(
            p.fetch(&here()).await,
            Err(ProviderError::Failed(_))
        ));
        assert!(matches!(
            p.geocode("x").await,
            Err(ProviderError::Failed(_))
        ));
    }

    #[test]
    fn credit_text() {
        let (http, _) = fake(Err("x"));
        assert_eq!(
            OpenMeteo::new(http).credit(),
            "Weather data by Open-Meteo.com (CC BY 4.0)"
        );
    }
}

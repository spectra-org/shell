//! Provider-independent weather data. Metric; the daemon converts units.
//!
//! Times are local and an adapter must emit exactly the documented format: the
//! QML slices these strings by position.

use serde::{Deserialize, Serialize};
use spectra_core::model::WeatherCondition;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Location {
    pub lat: f64,
    pub lon: f64,
    pub name: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Current {
    pub condition: WeatherCondition,
    pub is_day: bool,
    pub temp_c: f64,
    pub feels_like_c: f64,
    pub humidity: u8,
    pub wind_kmh: f64,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Hour {
    /// Local `YYYY-MM-DDTHH:MM`.
    pub time: String,
    pub condition: WeatherCondition,
    pub temp_c: f64,
    pub precip: Option<u8>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Day {
    /// Local `YYYY-MM-DD`.
    pub date: String,
    pub condition: WeatherCondition,
    pub high_c: Option<f64>,
    pub low_c: Option<f64>,
    /// Local `YYYY-MM-DDTHH:MM`.
    pub sunrise: Option<String>,
    /// Local `YYYY-MM-DDTHH:MM`.
    pub sunset: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Report {
    pub current: Current,
    pub hourly: Vec<Hour>,
    pub daily: Vec<Day>,
}

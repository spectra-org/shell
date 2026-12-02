use serde::{Deserialize, Serialize};

fn default_weather_look() -> String {
    "tiles".into()
}

fn default_weather_hours() -> String {
    "curve".into()
}

/// Weather condition, provider-neutral.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum WeatherCondition {
    Clear,
    Cloudy,
    Fog,
    Rain,
    Snow,
    Storm,
}

/// Current conditions in the configured units; `updated` is unix seconds.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct WeatherCurrent {
    pub condition: WeatherCondition,
    pub is_day: bool,
    pub temp: f64,
    pub feels_like: f64,
    pub humidity: u8,
    pub wind: f64,
    pub high: Option<f64>,
    pub low: Option<f64>,
    pub updated: u64,
}

/// Weather widget configuration.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct WeatherWidgetInfo {
    pub enable: bool,
    pub monitor: String,
    pub monitors: Vec<String>,
    pub position: String,
    pub size: u32,
    /// `covered`, `busy` or `off`.
    pub follow: String,
    /// As configured (roles, ports, `desc:`); empty = every monitor.
    pub follow_monitors: Vec<String>,
    /// `follow_monitors` resolved to connected monitor names, in order.
    pub follow_targets: Vec<String>,
    /// `float` or `dock`.
    pub place: String,
    /// `panel` or `card`.
    pub dock: String,
    /// `tiles` (default), `hero` or `minimal`.
    #[serde(default = "default_weather_look")]
    pub look: String,
    /// `curve` (default), `columns` or `toggle`.
    #[serde(default = "default_weather_hours")]
    pub hours: String,
}

impl Default for WeatherWidgetInfo {
    fn default() -> Self {
        WeatherWidgetInfo {
            enable: true,
            monitor: "main".into(),
            monitors: Vec::new(),
            position: "top-right".into(),
            size: 360,
            follow: "covered".into(),
            follow_monitors: Vec::new(),
            follow_targets: Vec::new(),
            place: "float".into(),
            dock: "panel".into(),
            look: default_weather_look(),
            hours: default_weather_hours(),
        }
    }
}

/// Weather configuration, current conditions and derived flags.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct WeatherInfo {
    pub enable: bool,
    pub units: String,
    pub name: Option<String>,
    pub credit: Option<String>,
    pub current: Option<WeatherCurrent>,
    pub stale: bool,
    pub widget: WeatherWidgetInfo,
    pub hidden: bool,
}

impl Default for WeatherInfo {
    fn default() -> Self {
        WeatherInfo {
            enable: true,
            units: "metric".into(),
            name: None,
            credit: None,
            current: None,
            stale: false,
            widget: WeatherWidgetInfo::default(),
            hidden: false,
        }
    }
}

/// One forecast hour; `time` is local ISO `YYYY-MM-DDTHH:MM`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct WeatherHour {
    pub time: String,
    pub condition: WeatherCondition,
    pub temp: f64,
    pub precip: Option<u8>,
}

/// One forecast day.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct WeatherDay {
    pub date: String,
    pub condition: WeatherCondition,
    pub high: Option<f64>,
    pub low: Option<f64>,
    pub sunrise: Option<String>,
    pub sunset: Option<String>,
}

/// The forecast lists, sent on request and on change, outside `state`.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct WeatherForecast {
    pub hourly: Vec<WeatherHour>,
    pub daily: Vec<WeatherDay>,
}

crate::part!(WeatherInfo = "weather");

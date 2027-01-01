//! Weather module: validates `[weather]`, finds the location, fetches and
//! caches the report, and publishes it in the configured units. Providers sit
//! behind interfaces; see `adapters`.

pub mod feature;
pub use feature::WeatherFeature;

pub mod adapters;
pub mod cache;
pub mod config;
pub mod http;
pub mod model;
pub mod node;
pub mod provider;
pub mod resolve;
pub mod run;
pub mod view;

pub use adapters::{IpLookupKind, ProviderKind, ip_locator, weather_provider};
pub use config::{Config, Units, WidgetConfig};
pub use http::{Http, system_http};
pub use model::{Current, Day, Hour, Location, Report};
pub use provider::{IpLocator, ProviderError, WeatherProvider};
pub use run::{Clock, Deps, deps, run};
pub use spectra_core::model::{ModeView, Position};

#[cfg(test)]
mod tests;

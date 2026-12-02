//! What the daemon needs from a weather source and an IP locator.

use std::fmt;

pub use spectra_core::rt::BoxFuture;

use crate::model::{Location, Report};

/// Never contains coordinates, IPs or place names.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum ProviderError {
    NotFound,
    Failed(String),
}

impl fmt::Display for ProviderError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NotFound => f.write_str("location not found"),
            Self::Failed(why) => f.write_str(why),
        }
    }
}

impl std::error::Error for ProviderError {}

pub trait WeatherProvider: Send + Sync {
    fn fetch<'a>(&'a self, at: &'a Location) -> BoxFuture<'a, Result<Report, ProviderError>>;
    fn geocode<'a>(&'a self, query: &'a str) -> BoxFuture<'a, Result<Location, ProviderError>>;
    fn credit(&self) -> &'static str;
}

pub trait IpLocator: Send + Sync {
    fn locate(&self) -> BoxFuture<'_, Result<Location, ProviderError>>;
}

//! Where the location comes from, and the widget's monitors and visibility.

use spectra_core::model::{Monitor, Roles};

use crate::config::Config;
use crate::model::Location;

/// `"lat,lon"` (spaces allowed), in or out of range; anything else is a place name.
pub fn parse_coords(s: &str) -> Option<(f64, f64)> {
    let (lat, lon) = s.split_once(',')?;
    Some((lat.trim().parse().ok()?, lon.trim().parse().ok()?))
}

/// The location setting. A configured location never falls back to the IP lookup.
#[derive(Clone, Debug, PartialEq)]
pub enum Source {
    Coords(Location),
    Place(String),
    Ip,
    Nothing,
}

impl Source {
    pub fn new(cfg: &Config, has_ip: bool) -> Self {
        match &cfg.location {
            Some(l) => match parse_coords(l) {
                Some((lat, lon)) => Source::Coords(Location {
                    lat,
                    lon,
                    name: None,
                }),
                None => Source::Place(l.trim().to_string()),
            },
            None if has_ip => Source::Ip,
            None => Source::Nothing,
        }
    }

    /// The cache key: a different setting ignores the cached file.
    pub fn key(&self) -> String {
        match self {
            Source::Coords(l) => format!("coords:{},{}", l.lat, l.lon),
            Source::Place(p) => format!("city:{p}"),
            Source::Ip => "ip".into(),
            Source::Nothing => "none".into(),
        }
    }
}

/// The spec's monitors, else the `main` role's monitor if connected.
pub fn widget_monitors(spec: &str, monitors: &[Monitor], roles: &Roles) -> Vec<String> {
    spectra_core::model::widget_monitors(spec, monitors, roles)
}

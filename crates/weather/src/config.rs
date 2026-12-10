//! The `[weather]` section.

use std::collections::BTreeMap;

use anyhow::{anyhow, bail};
use serde::Deserialize;
use spectra_core::model::{
    DockLook, Follow, ModeView, Place, Position, check_follow_monitors, check_place,
};

use crate::adapters::{IpLookupKind, ProviderKind, valid_coords};
use crate::resolve::parse_coords;

/// Shown units; the cache stays metric, so a change needs no refetch.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Units {
    /// °C and km/h.
    Metric,
    /// °F and mph.
    Imperial,
}

impl Units {
    pub fn as_str(self) -> &'static str {
        match self {
            Units::Metric => "metric",
            Units::Imperial => "imperial",
        }
    }
}

/// The widget's look.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Look {
    /// Condition-tinted hero.
    Hero,
    /// Tiles like the home and lock cards (default).
    #[default]
    Tiles,
    /// One line and the temperature curve.
    Minimal,
}

impl Look {
    pub fn as_str(self) -> &'static str {
        match self {
            Look::Hero => "hero",
            Look::Tiles => "tiles",
            Look::Minimal => "minimal",
        }
    }
}

/// How the hours and days show.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Hours {
    /// A temperature curve and three days with range bars (default).
    #[default]
    Curve,
    /// Hour columns and day rows.
    Columns,
    /// One strip with an Hours | Days switch.
    Toggle,
}

impl Hours {
    pub fn as_str(self) -> &'static str {
        match self {
            Hours::Curve => "curve",
            Hours::Columns => "columns",
            Hours::Toggle => "toggle",
        }
    }
}

/// `[weather.widget]`: the desktop weather widget.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct WidgetConfig {
    /// Off: no weather widget.
    pub enable: bool,
    /// Its home monitor: a role (`main`, `secondary`, `left-of-main` ...), a
    /// `model:`/`serial:`/`make:`/`desc:` spec or a connector. A default:
    /// "Show on" (right-click) is remembered.
    pub monitor: String,
    pub position: Position,
    /// Card width in px, 160-1200.
    #[schemars(range(min = 160, max = 1200))]
    pub size: u32,
    pub follow: Follow,
    /// Monitors (roles, ports or `desc:`) it may move to, in order; empty:
    /// home, then every monitor left to right.
    pub follow_monitors: Vec<String>,
    /// On the desktop or docked to the edge of `position`.
    pub place: Place,
    /// The docked shape.
    pub dock: DockLook,
    /// The look.
    pub look: Look,
    /// How the hours and days show.
    pub hours: Hours,
    /// While only one monitor is connected (a laptop alone): `show` (default)
    /// or `hide` (a crowded small screen); back with a second monitor.
    pub single_monitor: spectra_core::model::SingleMonitor,
}

impl Default for WidgetConfig {
    fn default() -> Self {
        Self {
            enable: true,
            monitor: "main".into(),
            position: Position::TopRight,
            size: 360,
            follow: Follow::Covered,
            follow_monitors: Vec::new(),
            place: Place::Float,
            dock: DockLook::Panel,
            look: Look::default(),
            hours: Hours::default(),
            single_monitor: Default::default(),
        }
    }
}

/// `[weather]`: current weather and forecast.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Off: no weather is fetched or shown.
    pub enable: bool,
    /// A place name (`"Vienna"`, looked up once by the geocoder) or
    /// `"lat,lon"`; unset: located by IP (`ip_lookup`).
    pub location: Option<String>,
    /// The shown place name (e.g. for coordinates).
    pub name: Option<String>,
    pub ip_lookup: IpLookupKind,
    pub provider: ProviderKind,
    pub units: Units,
    /// Minutes between fetches, 15-360.
    #[schemars(range(min = 15, max = 360))]
    pub refresh_min: u32,
    pub widget: WidgetConfig,
    /// Per mode (`gaming`, `sharing`, `locked` or one of `[modes.<name>]`):
    /// `"normal"` or `"hidden"`.
    pub modes: BTreeMap<String, ModeView>,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            enable: true,
            location: None,
            name: None,
            ip_lookup: IpLookupKind::default(),
            provider: ProviderKind::default(),
            units: Units::Metric,
            refresh_min: 30,
            widget: WidgetConfig::default(),
            modes: BTreeMap::new(),
        }
    }
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        self.validate_inner().map_err(|e| anyhow!("weather: {e}"))
    }

    fn validate_inner(&self) -> anyhow::Result<()> {
        if let Some(l) = &self.location {
            if l.trim().is_empty() {
                bail!("location must not be empty");
            }
            if let Some((lat, lon)) = parse_coords(l)
                && !valid_coords(lat, lon)
            {
                bail!("location: coordinates out of range");
            }
        }
        if self.name.as_ref().is_some_and(|n| n.trim().is_empty()) {
            bail!("name must not be empty");
        }
        if !(15..=360).contains(&self.refresh_min) {
            bail!("refresh_min must be 15-360, got {}", self.refresh_min);
        }
        let m = &self.widget.monitor;
        if m.is_empty() || m == "desc:" {
            bail!("widget.monitor {m:?} must be a role, a port or a desc: spec");
        }
        if !(160..=1200).contains(&self.widget.size) {
            bail!("widget.size must be 160-1200, got {}", self.widget.size);
        }
        check_follow_monitors(&self.widget.follow_monitors).map_err(|e| anyhow!(e))?;
        check_place(self.widget.place, self.widget.position).map_err(|e| anyhow!(e))?;
        for k in self.modes.keys() {
            if spectra_core::model::Mode::parse(k).is_err() {
                bail!("modes: {k:?} is not a mode name");
            }
        }
        Ok(())
    }
}

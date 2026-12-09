//! The big clock (163): the lock's clock and date as a desktop widget. The
//! daemon validates `[clock]`, resolves its monitors and mode visibility and
//! publishes `state.clock`; the shell draws it and moves it (follow, drift).

pub mod feature;
pub use feature::ClockFeature;

pub mod resolve;

use std::collections::BTreeMap;
use std::future::Future;

use anyhow::{anyhow, bail};
use serde::Deserialize;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{ClockInfo, Mode, Monitor, Roles, check_follow_monitors};
pub use spectra_core::model::{Follow, ModeView};
use spectra_core::rt::sync::broadcast::error::RecvError;

/// `[clock]`: the big clock.
#[derive(Deserialize, Debug, Clone, Default, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    pub widget: WidgetConfig,
    /// Per mode (`gaming`, `sharing`, `locked` or one of `[modes.<name>]`):
    /// `"normal"` or `"hidden"`. Unset, `locked` is `"hidden"` (the lock
    /// draws its own clock).
    pub modes: BTreeMap<String, ModeView>,
}

/// `[clock.widget]`: the lock's clock and date on the desktop, under windows.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct WidgetConfig {
    /// On: the big clock shows. Off by default.
    pub enable: bool,
    /// Its home monitor: a role (`main`, `right-of-main` ...), a
    /// `model:`/`serial:`/`make:`/`desc:` spec or a connector; one that
    /// matches nothing: the main monitor.
    pub monitor: String,
    /// When it moves to another monitor and back: `busy` (default: any
    /// window on its monitor's workspace), `covered` (a window over it) or
    /// `off` (it stays).
    pub follow: Follow,
    /// Monitors (roles, ports or `desc:`) it may move to, in order; empty:
    /// home, then every monitor left to right.
    pub follow_monitors: Vec<String>,
    /// It moves a few pixels each minute along a slow figure-eight around
    /// its place (against burn-in); off (default): it stays exactly where
    /// the lock draws its clock.
    pub drift: bool,
    /// While only one monitor is connected (a laptop alone): `show` (default)
    /// or `hide` (a crowded small screen); back with a second monitor.
    pub single_monitor: spectra_core::model::SingleMonitor,
}

impl Default for WidgetConfig {
    fn default() -> Self {
        let i = spectra_core::model::ClockWidgetInfo::default();
        Self {
            enable: i.enable,
            monitor: i.monitor,
            follow: Follow::Busy,
            follow_monitors: i.follow_monitors,
            drift: i.drift,
            single_monitor: Default::default(),
        }
    }
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        self.validate_inner().map_err(|e| anyhow!("clock: {e}"))
    }

    fn validate_inner(&self) -> anyhow::Result<()> {
        let m = &self.widget.monitor;
        if m.is_empty() || m == "desc:" {
            bail!("widget.monitor {m:?} must be a role, a port or a desc: spec");
        }
        check_follow_monitors(&self.widget.follow_monitors).map_err(|e| anyhow!(e))?;
        for k in self.modes.keys() {
            if Mode::parse(k).is_err() {
                bail!("modes: {k:?} is not a mode name");
            }
        }
        Ok(())
    }
}

/// The modes that hide the clock: the configured ones, and `locked`
/// unless it is set `"normal"`.
pub fn hidden_modes(cfg: &Config) -> Vec<Mode> {
    let mut out: Vec<Mode> = cfg
        .modes
        .iter()
        .filter(|(_, v)| **v == ModeView::Hidden)
        .filter_map(|(m, _)| Mode::parse(m).ok())
        .collect();
    if !cfg.modes.contains_key("locked") {
        out.push(Mode::Locked);
    }
    out
}

fn compute(cfg: &Config, monitors: &[Monitor], roles: &Option<Roles>, hidden: bool) -> ClockInfo {
    // Until roles are known no spec can resolve: leave the monitors empty.
    let r = roles.clone().unwrap_or_default();
    let ms = if roles.is_some() { monitors } else { &[] };
    resolve::clock_info(cfg, ms, &r, hidden)
}

pub fn run(bus: Bus, cfg: Config) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut monitors: Vec<Monitor> = Vec::new();
        let mut roles: Option<Roles> = None;
        let mut hidden = false;
        let mut last = compute(&cfg, &monitors, &roles, hidden);
        bus.publish(Event::slice(last.clone()));
        loop {
            match rx.recv().await {
                Ok(Event::WindowsChanged(s)) => monitors = s.monitors,
                Ok(Event::RolesChanged(r)) => roles = Some(r),
                Ok(Event::Settings { feature, values }) if feature == "clock" => {
                    hidden = spectra_core::reactions::get(&values, "hidden", false)
                }
                Ok(_) => continue,
                Err(RecvError::Lagged(n)) => eprintln!("clock: bus lagged, skipped {n} events"),
                Err(RecvError::Closed) => return Ok(()),
            }
            let next = compute(&cfg, &monitors, &roles, hidden);
            if next != last {
                last = next.clone();
                bus.publish(Event::slice(next));
            }
        }
    }
}

#[cfg(test)]
mod tests;

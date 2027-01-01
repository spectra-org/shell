//! OSD module: validates `[osd]`, resolves target monitors and mode
//! visibility, and publishes `OsdInfoChanged`.

pub mod feature;
pub use feature::OsdFeature;

pub mod resolve;

use std::collections::BTreeMap;
use std::future::Future;

use anyhow::{anyhow, bail};
use serde::Deserialize;
use spectra_core::bus::{Bus, Event};
pub use spectra_core::model::ModeView;
use spectra_core::model::{Monitor, OsdInfo, Roles};
pub use spectra_core::model::{OsdLook, OsdOrientation};
use spectra_core::rt::sync::broadcast::error::RecvError;

const ENTRIES: [&str; 4] = ["volume", "mic", "brightness", "keyboard"];

/// `[osd]`: the on-screen display for volume, mic and brightness.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Off: no OSD.
    pub enable: bool,
    /// What it shows, in order: `"volume"`, `"mic"`, `"brightness"`, `"keyboard"`
    /// (the keyboard backlight; only where there is one).
    pub entries: Vec<String>,
    /// Milliseconds it stays up after the last change (and while the pointer
    /// is on it), 200-30000.
    #[schemars(range(min = 200, max = 30000))]
    pub hide_delay_ms: u64,
    /// Where it shows: `"focused"`, `"all"`, a role (`"main"`) or a monitor
    /// spec; a spec that matches nothing falls back to the focused monitor.
    pub monitor: String,
    /// Per mode (`gaming`, `sharing`, `locked` or one of `[modes.<name>]`):
    /// `"normal"` or `"hidden"`.
    pub modes: BTreeMap<String, ModeView>,
    pub look: OsdLook,
    pub orientation: OsdOrientation,
    /// A 1 px strip on every monitor's free right edge shows the OSD on hover.
    pub hover: bool,
    /// The design's `osd` slot (`[designs.<name>.layout]`, set by the config
    /// loader): it replaces `entries`.
    #[serde(skip)]
    pub slot: Option<Vec<String>>,
}

impl Default for Config {
    fn default() -> Self {
        let i = OsdInfo::default();
        Self {
            enable: i.enable,
            entries: i.entries,
            hide_delay_ms: i.hide_delay_ms,
            monitor: i.monitor,
            modes: BTreeMap::new(),
            look: i.look,
            orientation: i.orientation,
            hover: i.hover,
            slot: None,
        }
    }
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        self.validate_inner().map_err(|e| anyhow!("osd: {e}"))
    }

    fn validate_inner(&self) -> anyhow::Result<()> {
        for e in &self.entries {
            if !ENTRIES.contains(&e.as_str()) {
                bail!("entries: unknown entry {e:?}");
            }
        }
        if !(200..=30000).contains(&self.hide_delay_ms) {
            bail!(
                "hide_delay_ms must be 200-30000, got {}",
                self.hide_delay_ms
            );
        }
        if self.monitor.is_empty() || self.monitor == "desc:" {
            bail!(
                "monitor {:?} must be \"focused\", \"all\" or a monitor spec",
                self.monitor
            );
        }
        for k in self.modes.keys() {
            if spectra_core::model::Mode::parse(k).is_err() {
                bail!("modes: {k:?} is not a mode name");
            }
        }
        Ok(())
    }
}

fn compute(cfg: &Config, monitors: &[Monitor], roles: &Option<Roles>, hidden: bool) -> OsdInfo {
    // Until roles are known no spec can resolve: leave the targets empty.
    let r = roles.clone().unwrap_or_default();
    let ms = if roles.is_some() { monitors } else { &[] };
    resolve::osd_info(cfg, ms, &r, hidden)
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
                Ok(Event::Settings { feature, values }) if feature == "osd" => {
                    hidden = spectra_core::reactions::get(&values, "hidden", false)
                }
                Ok(_) => continue,
                Err(RecvError::Lagged(n)) => eprintln!("osd: bus lagged, skipped {n} events"),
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

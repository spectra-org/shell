//! The low and critical warnings (166 BW1): one notification each per
//! discharge; plugging in rearms them. No action of its own (rules can).

use spectra_core::model::{Charge, PowerInfo};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Level {
    Low,
    Critical,
}

#[derive(Debug, Default)]
pub struct Warner {
    low: bool,
    critical: bool,
    /// The next reading only arms (a config reload must not warn again).
    quiet_once: bool,
}

impl Warner {
    /// `quiet_first`: levels already passed at the first reading count as
    /// warned (a reload, not the daemon's start).
    pub fn new(quiet_first: bool) -> Self {
        Warner {
            quiet_once: quiet_first,
            ..Default::default()
        }
    }

    /// The warning `now` calls for, if any.
    pub fn step(&mut self, now: &PowerInfo) -> Option<Level> {
        let quiet = std::mem::take(&mut self.quiet_once);
        if !now.present || !now.on_battery || now.charge != Charge::Discharging {
            if !now.on_battery {
                self.low = false;
                self.critical = false;
            }
            return None;
        }
        let level = if now.critical > 0 && now.percent <= now.critical && !self.critical {
            self.critical = true;
            self.low = true;
            Some(Level::Critical)
        } else if now.percent <= now.low && !self.low {
            self.low = true;
            Some(Level::Low)
        } else {
            None
        };
        level.filter(|_| !quiet)
    }
}

/// "38 min", "3 h 12 min".
pub fn duration(s: u64) -> String {
    let m = s.div_ceil(60);
    if m < 60 {
        format!("{m} min")
    } else {
        format!("{} h {:02} min", m / 60, m % 60)
    }
}

/// The notification's summary and body.
pub fn text(level: Level, p: &PowerInfo) -> (String, String) {
    let left = (p.time_left_s > 0).then(|| format!("About {} left. ", duration(p.time_left_s)));
    let left = left.unwrap_or_default();
    match level {
        Level::Low => (
            format!("Battery low · {} %", p.percent),
            format!("{left}Plug in soon."),
        ),
        Level::Critical => (
            format!("Battery critical · {} %", p.percent),
            format!("{left}Plug in now."),
        ),
    }
}

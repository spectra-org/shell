//! Time windows over the day (136): the clock with the sun filled in, the
//! exact deadline of the next window boundary, and when a mode's condition
//! flips next (`spectra rules explain`).

use std::time::Duration;

use serde_json::Value;
use spectra_core::model::{Manual, Mode};
use spectra_core::rt::time::Instant;

use super::Engine;
use super::eval::{Local, eval};
use crate::model::{Clock, Cond, Endpoint};

/// Days ahead the next-change scan looks (a weekly `days` list fits).
const SCAN_DAYS: u32 = 8;

/// When a condition flips next: `days` from today at `at`, to `on`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Flip {
    pub days: u32,
    pub at: u16,
    pub on: bool,
}

impl Flip {
    pub fn to_json(self, local: Local) -> Value {
        let day = (self.days > 0)
            .then(|| serde_json::to_value(local.later(self.days, 0).weekday).unwrap_or_default());
        serde_json::json!({ "at": Clock(self.at).to_string(), "day": day, "on": self.on })
    }
}

impl Engine {
    /// The clock now, with the sun from `[reactions] location`.
    pub(super) fn now(&self) -> Local {
        self.with_sun((self.clock)())
    }

    pub(super) fn with_sun(&self, mut l: Local) -> Local {
        l.sun = self
            .c
            .location
            .map(|(lat, lon)| crate::sun::times(l.date, lat, lon, l.offset_min));
        l
    }

    /// The boundaries of every window on `l`'s day, midnight included
    /// (`days` change then), sorted.
    fn boundaries(&self, l: Local) -> Vec<u16> {
        let mut out: Vec<u16> = self
            .endpoints
            .iter()
            .filter_map(|e| e.resolve(l.sun))
            .chain([0])
            .collect();
        out.sort_unstable();
        out.dedup();
        out
    }

    /// The instant of the next window boundary after `now` (at least a
    /// second ahead); `None` without time conditions.
    pub(super) fn next_boundary(&self, now: Instant) -> Option<Instant> {
        if !self.uses_time {
            return None;
        }
        let l = self.now();
        let today = self.boundaries(l).into_iter().find(|b| *b > l.minutes);
        let ahead = match today {
            Some(b) => b - l.minutes,
            None => 1440 - l.minutes + self.boundaries(self.with_sun(l.later(1, 0)))[0],
        };
        let secs = u64::from(ahead) * 60 - u64::from(l.seconds.min(59));
        Some(now + Duration::from_secs(secs.max(1)))
    }

    /// When `c` (with the other modes as they are now) next changes its
    /// truth, within `SCAN_DAYS`.
    pub(super) fn next_flip(&self, c: &Cond, l: Local) -> Option<Flip> {
        let active = self.active();
        let active: Vec<&Mode> = active.iter().collect();
        let now = eval(c, &self.leaves, &active, l);
        for days in 0..SCAN_DAYS {
            let day = self.with_sun(l.later(days, 0));
            for b in self.boundaries(day) {
                if days == 0 && b <= l.minutes {
                    continue;
                }
                let at = self.with_sun(l.later(days, b));
                if eval(c, &self.leaves, &active, at) != now {
                    return Some(Flip {
                        days,
                        at: b,
                        on: !now,
                    });
                }
            }
        }
        None
    }

    /// The next change of a mode that follows the clock: (mode, flip).
    pub(super) fn next_change(&self, l: Local) -> Option<(Mode, Flip)> {
        self.c
            .modes
            .iter()
            .zip(&self.modes)
            .filter(|(m, s)| s.manual == Manual::Auto && uses_clock(m.def.active_while.as_ref()))
            .filter_map(|(m, _)| {
                let f = self.next_flip(m.def.active_while.as_ref()?, l)?;
                Some((m.mode.clone(), f))
            })
            .min_by_key(|(_, f)| (f.days, f.at))
    }
}

/// Whether the condition looks at the clock at all.
pub(super) fn uses_clock(c: Option<&Cond>) -> bool {
    let mut all = Vec::new();
    if let Some(c) = c {
        c.walk(&mut all);
    }
    all.iter()
        .any(|c| matches!(c, Cond::Time { .. } | Cond::Days(_)))
}

/// Whether two modes' conditions can hold at once. Only conditions on the
/// clock alone are judged (every minute of a week around each solstice and
/// equinox, sun times from `location`); anything else may overlap.
pub fn may_overlap(a: &Cond, b: &Cond, location: Option<(f64, f64)>) -> bool {
    let clock_only = |c: &Cond| {
        let mut all = Vec::new();
        c.walk(&mut all);
        all.iter().all(|c| {
            matches!(
                c,
                Cond::Time { .. } | Cond::Days(_) | Cond::Not(_) | Cond::Any(_) | Cond::All(_)
            )
        })
    };
    if !clock_only(a) || !clock_only(b) {
        return true;
    }
    let leaves = super::eval::Leaves::empty();
    let offset = chrono::Local::now().offset().local_minus_utc() / 60;
    let start = Local::at(crate::model::Weekday::Mon, 0);
    for anchor in [0u32, 91, 183, 274] {
        for day in anchor..anchor + 7 {
            let mut l = start.later(day, 0);
            l.offset_min = offset;
            l.sun = location.map(|(lat, lon)| crate::sun::times(l.date, lat, lon, offset));
            for minute in 0..1440 {
                let at = Local {
                    minutes: minute,
                    ..l
                };
                if eval(a, &leaves, &[], at) && eval(b, &leaves, &[], at) {
                    return true;
                }
            }
        }
    }
    false
}

/// Every window end in the compiled modes and rules.
pub(super) fn collect(c: &crate::Compiled) -> Vec<Endpoint> {
    let mut out = Vec::new();
    for cond in super::eval::all_conds(c) {
        if let Cond::Time { from, to } = cond {
            out.extend([*from, *to]);
        }
    }
    out
}

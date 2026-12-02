//! Conditions: the features' leaves follow the bus; the core's are
//! evaluated from the active modes and the local clock.

use std::collections::HashMap;

use serde_json::Value;
use spectra_core::bus::Event;
use spectra_core::model::Mode;
use spectra_core::reactions::Observe;

use crate::compile::Compiled;
use crate::model::{Cond, Endpoint, Sun, Weekday};

/// The local date and time, and the sun that day (with a location).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Local {
    pub date: chrono::NaiveDate,
    pub weekday: Weekday,
    /// Minutes after midnight.
    pub minutes: u16,
    pub seconds: u8,
    /// The zone's offset east of UTC, in minutes.
    pub offset_min: i32,
    /// Seconds since the Unix epoch (persisted roll ages).
    pub epoch: i64,
    /// Filled in by the engine from `[reactions] location`.
    pub sun: Option<Sun>,
}

impl Local {
    /// A Monday-based week in November 2026, at `minutes`, in UTC (tests
    /// and the next-change scan).
    pub fn at(weekday: Weekday, minutes: u16) -> Local {
        let monday = chrono::NaiveDate::from_ymd_opt(2026, 11, 23).expect("a date");
        let date = monday + chrono::Days::new(weekday as u64);
        Local {
            date,
            weekday,
            minutes,
            seconds: 0,
            offset_min: 0,
            epoch: 1_795_392_000 + i64::from(weekday as u8) * 86_400 + i64::from(minutes) * 60,
            sun: None,
        }
    }

    /// The same clock `days` days later at `minutes` (the sun is the
    /// caller's to fill in).
    pub fn later(&self, days: u32, minutes: u16) -> Local {
        let date = self.date + chrono::Days::new(days.into());
        Local {
            date,
            weekday: Weekday::from_monday(self.weekday as u32 + days),
            minutes,
            seconds: 0,
            epoch: self.epoch - i64::from(self.minutes) * 60 - i64::from(self.seconds)
                + i64::from(days) * 86_400
                + i64::from(minutes) * 60,
            sun: None,
            ..*self
        }
    }
}

/// The window `[from, to)` in minutes today; `None` when an end has no
/// time today (no sunrise, or no location).
fn window(from: &Endpoint, to: &Endpoint, now: Local) -> Option<(u16, u16)> {
    Some((from.resolve(now.sun)?, to.resolve(now.sun)?))
}

fn in_window(from: &Endpoint, to: &Endpoint, now: Local) -> bool {
    let Some((f, t)) = window(from, to, now) else {
        return false;
    };
    let m = now.minutes;
    if f <= t {
        f <= m && m < t
    } else {
        m >= f || m < t
    }
}

/// In the part after midnight of a window that started yesterday.
fn after_midnight(c: &Cond, now: Local) -> bool {
    let Cond::Time { from, to } = c else {
        return false;
    };
    window(from, to, now).is_some_and(|(f, t)| f > t && now.minutes < t)
}

/// `now` as a `days` beside a time window in `all` sees it: the day the
/// window started (136).
fn days_view(cs: &[Cond], now: Local) -> Local {
    if cs.iter().any(|c| after_midnight(c, now)) {
        Local {
            weekday: Weekday::from_monday(now.weekday as u32 + 6),
            ..now
        }
    } else {
        now
    }
}

struct Leaf {
    params: Value,
    observe: Observe,
    value: bool,
}

/// Every feature condition the modes and rules use, once per params.
pub struct Leaves {
    leaves: Vec<Leaf>,
    index: HashMap<String, usize>,
}

fn key(kind: &str, params: &Value) -> String {
    format!("{kind}\u{0}{params}")
}

pub fn all_conds(c: &Compiled) -> Vec<&Cond> {
    let mut out = Vec::new();
    for m in &c.modes {
        if let Some(a) = &m.def.active_while {
            a.walk(&mut out);
        }
    }
    for r in &c.rules {
        r.rule.when.iter().for_each(|w| w.walk(&mut out));
    }
    out
}

pub fn uses_time(c: &Compiled) -> bool {
    all_conds(c)
        .iter()
        .any(|c| matches!(c, Cond::Time { .. } | Cond::Days(_)))
}

impl Leaves {
    /// No feature conditions (a clock-only condition needs none).
    pub fn empty() -> Leaves {
        Leaves {
            leaves: Vec::new(),
            index: HashMap::new(),
        }
    }

    pub fn new(c: &Compiled) -> Leaves {
        let mut l = Leaves {
            leaves: Vec::new(),
            index: HashMap::new(),
        };
        for cond in all_conds(c) {
            let Cond::Feature { kind, params } = cond else {
                continue;
            };
            let k = key(kind, params);
            let Some((_, observe)) = c.registry.conditions.iter().find(|(i, _)| i.kind == kind)
            else {
                continue;
            };
            if !l.index.contains_key(&k) {
                l.index.insert(k, l.leaves.len());
                l.leaves.push(Leaf {
                    params: params.clone(),
                    observe: observe.clone(),
                    value: false,
                });
            }
        }
        l
    }

    /// Folds `e` in; true if a leaf changed.
    pub fn observe(&mut self, e: &Event) -> bool {
        let mut changed = false;
        for l in &mut self.leaves {
            if let Some(v) = (l.observe)(&l.params, e)
                && v != l.value
            {
                l.value = v;
                changed = true;
            }
        }
        changed
    }

    fn get(&self, kind: &str, params: &Value) -> bool {
        self.index
            .get(&key(kind, params))
            .is_some_and(|i| self.leaves[*i].value)
    }
}

/// Whether `c` holds with `active` modes on at `now`.
pub fn eval(c: &Cond, leaves: &Leaves, active: &[&Mode], now: Local) -> bool {
    match c {
        Cond::Mode(m) => active.contains(&m),
        Cond::Not(c) => !eval(c, leaves, active, now),
        Cond::Any(cs) => cs.iter().any(|c| eval(c, leaves, active, now)),
        Cond::All(cs) => {
            let days = days_view(cs, now);
            cs.iter().all(|c| match c {
                Cond::Days(_) => eval(c, leaves, active, days),
                c => eval(c, leaves, active, now),
            })
        }
        Cond::Time { from, to } => in_window(from, to, now),
        Cond::Days(d) => d.contains(&now.weekday),
        Cond::Feature { kind, params } => leaves.get(kind, params),
    }
}

fn plain(v: &Value) -> String {
    v.as_str()
        .map(String::from)
        .unwrap_or_else(|| v.to_string())
}

/// A condition's params, short: ` app=vesktop`, ` zoom|teams`.
fn params_text(p: &Value) -> String {
    let one = |v: &Value| match v {
        Value::Array(a) => a.iter().map(plain).collect::<Vec<_>>().join("|"),
        v => plain(v),
    };
    match p {
        Value::Null => String::new(),
        Value::Object(m) => m.iter().map(|(k, v)| format!(" {k}={}", one(v))).collect(),
        v => format!(" {}", one(v)),
    }
}

/// `c` in words with each part's truth now, e.g. `any(sharing.held =
/// false, mode sharing = true)` (`spectra rules explain`).
pub fn describe(c: &Cond, leaves: &Leaves, active: &[&Mode], now: Local) -> String {
    let d = |c: &Cond| describe(c, leaves, active, now);
    let is = eval(c, leaves, active, now);
    match c {
        Cond::Not(x) => format!("not({})", d(x)),
        Cond::Any(cs) | Cond::All(cs) => {
            let name = if matches!(c, Cond::Any(_)) {
                "any"
            } else {
                "all"
            };
            let days = if name == "all" {
                days_view(cs, now)
            } else {
                now
            };
            let parts: Vec<String> = cs
                .iter()
                .map(|c| match c {
                    Cond::Days(_) => describe(c, leaves, active, days),
                    c => d(c),
                })
                .collect();
            format!("{name}({})", parts.join(", "))
        }
        Cond::Mode(m) => format!("mode {m} = {is}"),
        Cond::Time { from, to } => {
            // The sun's ends with today's time, e.g. `sunset (16:02)`.
            let end = |e: &Endpoint| match (e.needs_sun(), e.resolve(now.sun)) {
                (false, _) => e.to_string(),
                (true, Some(m)) => format!("{e} ({})", crate::model::Clock(m)),
                (true, None) => format!("{e} (none today)"),
            };
            format!("time {}-{} = {is}", end(from), end(to))
        }
        Cond::Days(ds) => {
            let names: Vec<String> = ds
                .iter()
                .map(|d| plain(&serde_json::to_value(d).unwrap_or_default()))
                .collect();
            format!("days {} = {is}", names.join(","))
        }
        Cond::Feature { kind, params } => format!("{kind}{} = {is}", params_text(params)),
    }
}

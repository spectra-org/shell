//! The reactions engine as a plain state machine (127): events in,
//! events to publish and rule firings out. The task around it
//! (`crate::task`) does the waiting and runs the firings.

mod eval;
mod explain;
mod fire;
mod modes;
mod random;
#[cfg(test)]
mod random_tests;
pub(crate) mod schedule;
#[cfg(test)]
mod schedule_tests;
mod share;
#[cfg(test)]
mod share_tests;
#[cfg(test)]
mod tests;

use std::collections::{BTreeMap, VecDeque};
use std::sync::Arc;

use serde_json::Value;
use spectra_core::bus::Event;
use spectra_core::model::{Manual, Mode, ModeStatus};
use spectra_core::protocol::ClientMsg;
use spectra_core::reactions::Settings;
use spectra_core::rt::time::Instant;

use crate::compile::Compiled;
use crate::model::{Action, Weekday};

pub use crate::SettingsInfo;
pub use eval::Local;
pub use random::{Rng, RollFile};
pub use share::{ItemInfo, Override, SharePrivacyInfo};

/// What the engine wants done.
#[derive(Debug, PartialEq)]
pub enum Out {
    Publish(Event),
    Fire(Firing),
    /// The random picks changed: `rules.json` (a `RollFile`) to save.
    SaveRolls(Value),
}

/// One rule (or a mode's `on_start`/`on_stop`) firing: its actions run in
/// order, in their own task.
#[derive(Clone, Debug, PartialEq)]
pub struct Firing {
    pub rule: String,
    pub trigger: String,
    /// The trigger's data (SPECTRA_EVENT for `run`).
    pub data: Value,
    pub actions: Vec<Action>,
    /// The rules that led here, this one last.
    pub cause: Vec<String>,
}

/// What a firing's task sends back.
#[derive(Debug)]
pub enum Internal {
    ModeSet {
        mode: Mode,
        to: Manual,
        cause: Vec<String>,
    },
    Failed {
        rule: String,
        error: String,
    },
}

struct ModeState {
    manual: Manual,
    active: bool,
    /// The flip waiting for its hysteresis: (to, when).
    pending: Option<(bool, Instant)>,
    /// The rule that set `manual`; `None`: by hand.
    by: Option<String>,
}

#[derive(Default)]
struct RuleState {
    last: Option<Instant>,
    recent: VecDeque<Instant>,
    paused: bool,
    debounce: Option<(Value, Vec<String>, Instant)>,
    /// The last failure Notice.
    noticed: Option<Instant>,
}

/// One remembered firing (`spectra rules explain`).
#[derive(Clone, Debug, PartialEq, serde::Serialize)]
pub struct Fired {
    pub rule: String,
    pub trigger: String,
    pub cause: Vec<String>,
    pub error: Option<String>,
}

pub struct Engine {
    c: Compiled,
    modes: Vec<ModeState>,
    rules: Vec<RuleState>,
    leaves: eval::Leaves,
    clock: Box<dyn Fn() -> Local + Send>,
    uses_time: bool,
    /// The 20 s safety poll: suspend, clock and zone changes.
    time_tick: Option<Instant>,
    /// Every window end, and the next boundary's instant.
    endpoints: Vec<crate::model::Endpoint>,
    boundary: Option<Instant>,
    rolls: random::Rolls,
    published: BTreeMap<String, Settings>,
    part: Option<SettingsInfo>,
    /// The mode states last published.
    states: Option<Arc<Vec<ModeStatus>>>,
    history: VecDeque<Fired>,
    /// This share's changes to what it hides (130).
    overrides: BTreeMap<crate::model::ShareItem, Override>,
    /// The override mode's own `set` from config, under the overrides.
    override_base: BTreeMap<String, Value>,
    share_published: Option<SharePrivacyInfo>,
}

/// How often time conditions are looked at again.
const TIME_TICK: std::time::Duration = std::time::Duration::from_secs(20);

impl Engine {
    pub fn new(c: Compiled, clock: Box<dyn Fn() -> Local + Send>) -> Engine {
        let leaves = eval::Leaves::new(&c);
        let uses_time = eval::uses_time(&c);
        let override_base = c
            .modes
            .iter()
            .find(|m| m.mode.name() == crate::compile::share::OVERRIDE)
            .map(|m| m.def.set.clone())
            .unwrap_or_default();
        Engine {
            endpoints: schedule::collect(&c),
            boundary: None,
            rolls: random::Rolls::new(random::clock_rng()),
            overrides: BTreeMap::new(),
            override_base,
            share_published: None,
            modes: c
                .modes
                .iter()
                .map(|_| ModeState {
                    manual: Manual::Auto,
                    active: false,
                    pending: None,
                    by: None,
                })
                .collect(),
            rules: c.rules.iter().map(|_| RuleState::default()).collect(),
            c,
            leaves,
            clock,
            uses_time,
            time_tick: None,
            published: BTreeMap::new(),
            states: None,
            part: None,
            history: VecDeque::new(),
        }
    }

    /// The random picks saved by the last run (`rules.json`).
    pub fn with_saved_rolls(mut self, f: RollFile) -> Engine {
        self.rolls.set_saved(f);
        self
    }

    /// The dice: `rng(n)` is a number below `n` (tests seed it).
    pub fn with_rng(mut self, rng: Rng) -> Engine {
        self.rolls.set_rng(rng);
        self
    }

    /// The first settings, the modes of time conditions, `daemon.start`.
    pub fn start(&mut self, now: Instant) -> Vec<Out> {
        if self.uses_time {
            self.time_tick = Some(now + TIME_TICK);
        }
        self.boundary = self.next_boundary(now);
        let mut out = self.recompute(now, &[]);
        out.extend(self.trigger_core("daemon.start", None, &[], now));
        out
    }

    pub fn on_event(&mut self, e: &Event, now: Instant) -> Vec<Out> {
        if let Event::Client(ClientMsg::Mode { mode, setting }) = e {
            return self.set_manual(mode, *setting, &[], now);
        }
        if let Event::ActionFailed { rule, error } = e {
            return self.failed(rule.clone(), error.clone(), now);
        }
        if let Event::PrivacyRequest {
            id,
            op,
            items,
            source,
        } = e
        {
            return self.privacy(*id, *op, items, source, now);
        }
        let changed = self.leaves.observe(e);
        let mut out = if changed {
            self.recompute(now, &[])
        } else {
            Vec::new()
        };
        out.extend(self.trigger_features(e, now));
        out
    }

    pub fn on_internal(&mut self, m: Internal, now: Instant) -> Vec<Out> {
        match m {
            Internal::ModeSet { mode, to, cause } => self.set_manual(&mode, to, &cause, now),
            Internal::Failed { rule, error } => self.failed(rule, error, now),
        }
    }

    /// Hysteresis, debounce and time conditions that came due.
    pub fn on_tick(&mut self, now: Instant) -> Vec<Out> {
        if self.time_tick.is_some_and(|t| t <= now) {
            self.time_tick = Some(now + TIME_TICK);
        }
        self.boundary = self.next_boundary(now);
        let mut out = self.recompute(now, &[]);
        out.extend(self.due_debounces(now));
        out
    }

    pub fn next_deadline(&self) -> Option<Instant> {
        let modes = self.modes.iter().filter_map(|m| m.pending.map(|p| p.1));
        let rules = self
            .rules
            .iter()
            .filter_map(|r| r.debounce.as_ref().map(|d| d.2));
        modes
            .chain(rules)
            .chain(self.time_tick)
            .chain(self.boundary)
            .chain(self.rolls.next())
            .min()
    }

    /// The active modes, in state order.
    pub fn active(&self) -> Vec<Mode> {
        let mut v: Vec<Mode> = self
            .c
            .modes
            .iter()
            .zip(&self.modes)
            .filter(|(_, s)| s.active)
            .map(|(m, _)| m.mode.clone())
            .collect();
        v.sort();
        v
    }

    /// The last firings, oldest first.
    pub fn history(&self) -> impl Iterator<Item = &Fired> {
        self.history.iter()
    }

    fn set_manual(&mut self, mode: &Mode, to: Manual, cause: &[String], now: Instant) -> Vec<Out> {
        let Some(i) = self.c.modes.iter().position(|m| &m.mode == mode) else {
            // A soft name (127): known only now that it is used.
            return match cause.last() {
                Some(rule) => self.failed(rule.clone(), format!("mode {mode} is not defined"), now),
                None => {
                    eprintln!("rules: no mode {mode}; `{to:?}` ignored");
                    Vec::new()
                }
            };
        };
        // Locked follows the lock screen only.
        if !self.c.modes[i].def.manual {
            return Vec::new();
        }
        self.modes[i].manual = to;
        self.modes[i].by = cause.last().cloned();
        self.recompute(now, cause)
    }

    fn failed(&mut self, rule: String, error: String, now: Instant) -> Vec<Out> {
        eprintln!("rules: {rule}: {error}");
        if let Some(f) = self.history.iter_mut().rev().find(|f| f.rule == rule) {
            f.error = Some(error.clone());
        }
        let Some(i) = self.c.rules.iter().position(|r| r.rule.name == rule) else {
            return Vec::new();
        };
        let st = &mut self.rules[i];
        if st
            .noticed
            .is_some_and(|t| now.duration_since(t) < std::time::Duration::from_secs(600))
        {
            return Vec::new();
        }
        st.noticed = Some(now);
        vec![Out::Publish(Event::Notice {
            summary: format!("Rule {rule} failed"),
            body: error,
        })]
    }

    fn remember(&mut self, f: Fired) {
        if self.history.len() == 200 {
            self.history.pop_front();
        }
        self.history.push_back(f);
    }
}

/// The local weekday and time now.
pub fn local_now() -> Local {
    use chrono::{Datelike, Offset, Timelike};
    let t = chrono::Local::now();
    Local {
        date: t.date_naive(),
        weekday: Weekday::from_monday(t.weekday().num_days_from_monday()),
        minutes: (t.hour() * 60 + t.minute()) as u16,
        seconds: t.second().min(59) as u8,
        offset_min: t.offset().fix().local_minus_utc() / 60,
        epoch: t.timestamp(),
        sun: None,
    }
}

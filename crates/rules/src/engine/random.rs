//! Random setting values (136): rolled when a mode starts winning the
//! setting, again every `every` while it wins, never the same value twice
//! in a row. The last pick per mode and setting is saved
//! (`<state>/spectra/rules.json`), so a restart or a config reload keeps it
//! until it is due.

use std::collections::{BTreeMap, BTreeSet};
use std::time::Duration;

use serde::{Deserialize, Serialize};
use serde_json::Value;
use spectra_core::rt::time::Instant;

use super::{Engine, Out};
use crate::model::{Clock, Random};

/// How long a saved pick without `every` survives a restart.
const KEEP_ONCE_S: i64 = 86_400;

pub type Rng = Box<dyn FnMut(usize) -> usize + Send>;

/// A pick in force.
pub(super) struct Roll {
    pub value: Value,
    /// When it was picked (epoch seconds).
    pub at: i64,
    /// The next roll; `None`: none (no `every`) or paused while outranked.
    pub next: Option<Instant>,
    pub next_epoch: Option<i64>,
    /// Came due while outranked: rolls when it wins again.
    pub due: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Saved {
    pub value: Value,
    pub at: i64,
}

/// `rules.json`.
#[derive(Debug, Default, Serialize, Deserialize)]
pub struct RollFile {
    pub version: u32,
    /// `"<mode>/<setting>"` → the last pick.
    pub rolls: BTreeMap<String, Saved>,
}

pub(super) struct Rolls {
    pub live: BTreeMap<(usize, String), Roll>,
    saved: BTreeMap<String, Saved>,
    /// Rolled by this engine: a saved pick is reused only before that.
    rolled: BTreeSet<String>,
    rng: Rng,
}

impl Rolls {
    pub fn new(rng: Rng) -> Rolls {
        Rolls {
            live: BTreeMap::new(),
            saved: BTreeMap::new(),
            rolled: BTreeSet::new(),
            rng,
        }
    }

    pub fn set_saved(&mut self, f: RollFile) {
        self.saved = f.rolls;
    }

    pub fn set_rng(&mut self, rng: Rng) {
        self.rng = rng;
    }

    pub fn next(&self) -> impl Iterator<Item = Instant> + '_ {
        self.live.values().filter_map(|r| r.next)
    }

    fn file(&self) -> Value {
        serde_json::to_value(RollFile {
            version: 1,
            rolls: self.saved.clone(),
        })
        .unwrap_or_default()
    }
}

/// A small xorshift seeded from the clock: no dependency for a dice roll.
pub(super) fn clock_rng() -> Rng {
    let mut s = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0x9e37_79b9, |d| d.as_nanos() as u64)
        | 1;
    Box::new(move |n| {
        s ^= s << 13;
        s ^= s >> 7;
        s ^= s << 17;
        (s % n.max(1) as u64) as usize
    })
}

impl Engine {
    /// Rolls the random values due now; the file to save when one changed.
    pub(super) fn roll(&mut self, now: Instant) -> Vec<Out> {
        let l = self.now();
        let modes = &self.modes;
        self.rolls.live.retain(|(i, _), _| modes[*i].active);
        let mut jobs = Vec::new();
        for (i, m) in self.c.modes.iter().enumerate() {
            if !self.modes[i].active {
                continue;
            }
            for (key, v) in &m.def.set {
                let Some(Ok(r)) = Random::of(v) else {
                    continue;
                };
                let wins = self.winner(key, None) == Some(i);
                jobs.push((i, key.clone(), r, wins, format!("{}/{key}", m.mode.name())));
            }
        }
        let mut changed = false;
        for (i, key, r, wins, name) in jobs {
            let cur = self.rolls.live.get_mut(&(i, key.clone()));
            let due = cur
                .as_ref()
                .is_none_or(|c| c.due || c.next.is_some_and(|n| n <= now));
            if !wins {
                // Outranked: the timer waits until it wins again.
                if let Some(c) = cur
                    && due
                {
                    c.next = None;
                    c.due = true;
                }
                continue;
            }
            if !due {
                continue;
            }
            let prev = cur.map(|c| c.value.clone());
            let every = r.every.map(|e| e as i64);
            let fresh = |s: &&Saved| {
                r.values.contains(&s.value) && l.epoch - s.at < every.unwrap_or(KEEP_ONCE_S)
            };
            let reuse = match prev {
                None if !self.rolls.rolled.contains(&name) => {
                    self.rolls.saved.get(&name).filter(fresh).cloned()
                }
                _ => None,
            };
            let (value, at) = match reuse {
                Some(s) => (s.value, s.at),
                None => {
                    let last =
                        prev.or_else(|| self.rolls.saved.get(&name).map(|s| s.value.clone()));
                    let mut choices: Vec<&Value> = r
                        .values
                        .iter()
                        .filter(|v| Some(*v) != last.as_ref())
                        .collect();
                    if choices.is_empty() {
                        choices = r.values.iter().collect();
                    }
                    let pick = choices[(self.rolls.rng)(choices.len()) % choices.len()].clone();
                    eprintln!("rules: {name} rolled {pick}");
                    self.rolls.saved.insert(
                        name.clone(),
                        Saved {
                            value: pick.clone(),
                            at: l.epoch,
                        },
                    );
                    changed = true;
                    (pick, l.epoch)
                }
            };
            self.rolls.rolled.insert(name);
            let next_epoch = every.map(|e| at + e);
            self.rolls.live.insert(
                (i, key),
                Roll {
                    value,
                    at,
                    next: next_epoch
                        .map(|n| now + Duration::from_secs((n - l.epoch).max(1) as u64)),
                    next_epoch,
                    due: false,
                },
            );
        }
        if changed {
            vec![Out::SaveRolls(self.rolls.file())]
        } else {
            Vec::new()
        }
    }

    /// A random setting's pick for `explain`: the value, when it was
    /// rolled and the next roll, as local times.
    pub(super) fn pick_json(&self, i: usize, key: &str) -> Option<Value> {
        let r = self.rolls.live.get(&(i, key.to_string()))?;
        let l = self.now();
        let clock = |epoch: i64| {
            let secs = i64::from(l.minutes) * 60 + i64::from(l.seconds) + epoch - l.epoch;
            Clock((secs.div_euclid(60)).rem_euclid(1440) as u16).to_string()
        };
        Some(serde_json::json!({
            "value": r.value,
            "rolled": clock(r.at),
            "next": r.next_epoch.filter(|_| r.next.is_some()).map(clock),
        }))
    }
}

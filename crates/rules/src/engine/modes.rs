//! Modes: on by hand or while `active_while` holds (with hysteresis); the
//! settings the active modes hold, resolved by priority.

use std::collections::BTreeMap;
use std::sync::Arc;
use std::time::Duration;

use serde_json::Value;
use spectra_core::bus::Event;
use spectra_core::model::{Manual, Mode, ModeStatus};
use spectra_core::reactions::Settings;
use spectra_core::rt::time::Instant;

use super::eval::eval;
use super::{Engine, Firing, Out, SettingsInfo};

/// Modes may depend on modes; this many passes settle any sane chain.
const PASSES: usize = 4;

impl Engine {
    /// Recomputes the modes; publishes their change, the `mode.*`
    /// triggers and `on_start`/`on_stop`, then the changed settings.
    pub(super) fn recompute(&mut self, now: Instant, cause: &[String]) -> Vec<Out> {
        let before = self.active();
        let local = self.now();
        for _ in 0..PASSES {
            let active: Vec<Mode> = self.active();
            let active: Vec<&Mode> = active.iter().collect();
            let mut changed = false;
            for (m, st) in self.c.modes.iter().zip(&mut self.modes) {
                let want = match st.manual {
                    Manual::On => true,
                    Manual::Off => false,
                    Manual::Auto => m
                        .def
                        .active_while
                        .as_ref()
                        .is_some_and(|c| eval(c, &self.leaves, &active, local)),
                };
                if want == st.active {
                    st.pending = None;
                    continue;
                }
                let ms = match (st.manual, want) {
                    (Manual::Auto, true) => m.def.start_after_ms,
                    (Manual::Auto, false) => m.def.stop_after_ms,
                    _ => 0,
                };
                match st.pending {
                    _ if ms == 0 => {}
                    Some((to, at)) if to == want && at <= now => {}
                    Some((to, _)) if to == want => continue,
                    _ => {
                        st.pending = Some((want, now + Duration::from_millis(ms.into())));
                        continue;
                    }
                }
                st.active = want;
                st.pending = None;
                changed = true;
                let why = match st.manual {
                    Manual::Auto if want => "its condition holds",
                    Manual::Auto => "its condition ended",
                    _ => "set by hand",
                };
                let by = cause
                    .last()
                    .map(|r| format!(" (rule {r})"))
                    .unwrap_or_default();
                eprintln!(
                    "rules: mode {} {} ({why}){by}",
                    m.mode,
                    if want { "on" } else { "off" }
                );
            }
            if !changed {
                break;
            }
        }
        self.end_overrides();
        let after = self.active();
        let mut out = Vec::new();
        if after != before {
            let listed = self.listed(&after);
            if listed != self.listed(&before) {
                out.push(Out::Publish(Event::ModesChanged(listed)));
            }
            for (kind, list, flip) in [
                ("mode.stop", &before, &after),
                ("mode.start", &after, &before),
            ] {
                for m in list.iter().filter(|m| !flip.contains(m)) {
                    out.extend(self.mode_actions(m, kind == "mode.start", cause));
                    out.extend(self.trigger_core(kind, Some(m), cause, now));
                }
            }
        }
        out.extend(self.states());
        out.extend(self.roll(now));
        out.extend(self.settings());
        out
    }

    /// `modes` without the hidden ones (`state.modes`).
    fn listed(&self, modes: &[Mode]) -> Vec<Mode> {
        modes
            .iter()
            .filter(|m| !self.c.modes.iter().any(|c| &c.mode == *m && c.def.hidden))
            .cloned()
            .collect()
    }

    /// The listed modes' states, when they differ from the last ones.
    fn states(&mut self) -> Option<Out> {
        let mut states: Vec<ModeStatus> = self
            .c
            .modes
            .iter()
            .zip(&self.modes)
            .filter(|(m, _)| !m.def.hidden)
            .map(|(m, s)| {
                let pending = s.pending.map(|p| p.0);
                let reason = match (s.manual, s.active, pending) {
                    (Manual::On | Manual::Off, ..) => match &s.by {
                        Some(rule) => format!("set by rule {rule}"),
                        None => "set by hand".into(),
                    },
                    (Manual::Auto, true, Some(false)) => "its condition ended".into(),
                    (Manual::Auto, true, _) | (Manual::Auto, false, Some(true)) => {
                        "its condition holds".into()
                    }
                    (Manual::Auto, false, _) => String::new(),
                };
                ModeStatus {
                    mode: m.mode.clone(),
                    on: s.active,
                    setting: s.manual,
                    switchable: m.def.manual,
                    reason,
                }
            })
            .collect();
        states.sort_by(|a, b| a.mode.cmp(&b.mode));
        if self.states.as_deref() == Some(&states) {
            return None;
        }
        let states = Arc::new(states);
        self.states = Some(states.clone());
        Some(Out::Publish(Event::ModeStatesChanged(states)))
    }

    fn mode_actions(&self, mode: &Mode, start: bool, cause: &[String]) -> Option<Out> {
        let m = self.c.modes.iter().find(|m| &m.mode == mode)?;
        let (actions, what) = if start {
            (&m.def.on_start, "on_start")
        } else {
            (&m.def.on_stop, "on_stop")
        };
        if actions.is_empty() {
            return None;
        }
        let rule = format!("modes.{mode}.{what}");
        let mut cause = cause.to_vec();
        cause.push(rule.clone());
        Some(Out::Fire(Firing {
            rule,
            trigger: if start { "mode.start" } else { "mode.stop" }.into(),
            data: serde_json::json!({ "mode": mode.name() }),
            actions: actions.clone(),
            cause,
        }))
    }

    /// Every registered setting's value now: the highest-priority active
    /// mode that sets it (equal: the one defined later), else its default.
    pub fn resolved(&self) -> BTreeMap<String, (Value, Option<Mode>)> {
        self.resolved_without(None)
    }

    /// As `resolved`, as if mode `skip` were off.
    pub(super) fn resolved_without(
        &self,
        skip: Option<&str>,
    ) -> BTreeMap<String, (Value, Option<Mode>)> {
        let mut out = BTreeMap::new();
        for s in &self.c.registry.settings {
            let winner = self.winner(s.key, skip).map(|i| {
                let m = &self.c.modes[i];
                (self.value_of(i, s.key), Some(m.mode.clone()))
            });
            out.insert(
                s.key.to_string(),
                winner.unwrap_or_else(|| (s.default.clone(), None)),
            );
        }
        out
    }

    /// The active mode that sets `key` with the highest priority (equal:
    /// the one defined later), as if mode `skip` were off.
    pub(super) fn winner(&self, key: &str, skip: Option<&str>) -> Option<usize> {
        self.c
            .modes
            .iter()
            .zip(&self.modes)
            .enumerate()
            .filter(|(_, (m, st))| {
                st.active && m.def.set.contains_key(key) && Some(m.mode.name()) != skip
            })
            .max_by_key(|(i, (m, _))| (m.def.priority, *i))
            .map(|(i, _)| i)
    }

    /// Mode `i`'s value of `key`: a random one's pick (136).
    fn value_of(&self, i: usize, key: &str) -> Value {
        let v = &self.c.modes[i].def.set[key];
        match crate::model::Random::of(v) {
            Some(Ok(r)) => self
                .rolls
                .live
                .get(&(i, key.to_string()))
                .map(|r| r.value.clone())
                .unwrap_or_else(|| r.values[0].clone()),
            _ => v.clone(),
        }
    }

    /// `Event::Settings` for each feature whose settings changed.
    fn settings(&mut self) -> Vec<Out> {
        let mut by_feature: BTreeMap<String, Settings> = BTreeMap::new();
        let resolved = self.resolved();
        let all = SettingsInfo(
            resolved
                .iter()
                .map(|(k, (v, _))| (k.clone(), v.clone()))
                .collect(),
        );
        let mut out = Vec::new();
        if self.part.as_ref() != Some(&all) {
            self.part = Some(all.clone());
            out.push(Out::Publish(Event::slice(all)));
        }
        for (key, (v, _)) in resolved {
            let (f, k) = key.split_once('.').unwrap_or((&key, ""));
            by_feature
                .entry(f.to_string())
                .or_default()
                .insert(k.to_string(), v);
        }
        for (feature, values) in by_feature {
            if self.published.get(&feature) != Some(&values) {
                self.published.insert(feature.clone(), values.clone());
                out.push(Out::Publish(Event::Settings { feature, values }));
            }
        }
        out.extend(self.share_part());
        out
    }
}

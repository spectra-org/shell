//! Rules: trigger, conditions, then the loop guard, debounce, cooldown
//! and the rate pause before a firing goes out.

use std::time::Duration;

use serde_json::Value;
use spectra_core::bus::Event;
use spectra_core::model::Mode;
use spectra_core::rt::time::Instant;

use super::eval::eval;
use super::{Engine, Fired, Firing, Out};

/// Chains deeper than this are dropped.
const MAX_DEPTH: usize = 4;
/// More firings than this in `RATE_WINDOW` pause the rule until a reload.
const RATE_MAX: usize = 20;
const RATE_WINDOW: Duration = Duration::from_secs(10);

impl Engine {
    /// The core's `mode.start`/`mode.stop`/`daemon.start`.
    pub(super) fn trigger_core(
        &mut self,
        kind: &str,
        mode: Option<&Mode>,
        cause: &[String],
        now: Instant,
    ) -> Vec<Out> {
        let data = mode
            .map(|m| serde_json::json!({ "mode": m.name() }))
            .unwrap_or(Value::Null);
        let hits: Vec<usize> = (0..self.c.rules.len())
            .filter(|i| {
                let on = &self.c.rules[*i].rule.on;
                on.kind == kind
                    && match (&on.params, mode) {
                        (Value::Null, _) => true,
                        (Value::String(want), Some(m)) => want == m.name(),
                        _ => false,
                    }
            })
            .collect();
        hits.into_iter()
            .filter_map(|i| self.consider(i, data.clone(), cause, now))
            .collect()
    }

    /// The features' triggers that `e` fires.
    pub(super) fn trigger_features(&mut self, e: &Event, now: Instant) -> Vec<Out> {
        let mut hits = Vec::new();
        for (i, r) in self.c.rules.iter().enumerate() {
            let on = &r.rule.on;
            let Some((_, matches)) = self
                .c
                .registry
                .triggers
                .iter()
                .find(|(k, _)| k.kind == on.kind)
            else {
                continue;
            };
            if let Some(data) = matches(&on.params, e) {
                hits.push((i, data));
            }
        }
        hits.into_iter()
            .filter_map(|(i, data)| self.consider(i, data, &[], now))
            .collect()
    }

    fn consider(&mut self, i: usize, data: Value, cause: &[String], now: Instant) -> Option<Out> {
        let r = &self.c.rules[i].rule;
        if !r.enable || self.rules[i].paused || cause.contains(&r.name) {
            return None;
        }
        if cause.len() >= MAX_DEPTH {
            eprintln!(
                "rules: {} not fired: chain too deep ({})",
                r.name,
                cause.join(" → ")
            );
            return None;
        }
        if r.debounce_ms > 0 {
            let at = now + Duration::from_millis(r.debounce_ms.into());
            self.rules[i].debounce = Some((data, cause.to_vec(), at));
            return None;
        }
        self.fire(i, data, cause.to_vec(), now)
    }

    pub(super) fn due_debounces(&mut self, now: Instant) -> Vec<Out> {
        let due: Vec<usize> = (0..self.rules.len())
            .filter(|i| self.rules[*i].debounce.as_ref().is_some_and(|d| d.2 <= now))
            .collect();
        due.into_iter()
            .filter_map(|i| {
                let (data, cause, _) = self.rules[i].debounce.take()?;
                self.fire(i, data, cause, now)
            })
            .collect()
    }

    fn fire(&mut self, i: usize, data: Value, mut cause: Vec<String>, now: Instant) -> Option<Out> {
        let active = self.active();
        let active: Vec<&Mode> = active.iter().collect();
        let local = self.now();
        let r = &self.c.rules[i].rule;
        if !r.when.iter().all(|c| eval(c, &self.leaves, &active, local)) {
            return None;
        }
        let st = &mut self.rules[i];
        if r.cooldown_ms > 0
            && st.last.is_some_and(|t| {
                now.duration_since(t) < Duration::from_millis(r.cooldown_ms.into())
            })
        {
            return None;
        }
        while st
            .recent
            .front()
            .is_some_and(|t| now.duration_since(*t) >= RATE_WINDOW)
        {
            st.recent.pop_front();
        }
        st.recent.push_back(now);
        st.last = Some(now);
        let name = r.name.clone();
        if st.recent.len() > RATE_MAX {
            st.paused = true;
            eprintln!(
                "rules: {name} fired more than {RATE_MAX} times in 10 s; paused until the config reloads"
            );
            return Some(Out::Publish(Event::Notice {
                summary: format!("Rule {name} paused"),
                body: format!(
                    "It fired more than {RATE_MAX} times in 10 seconds; it stays off until the config reloads."
                ),
            }));
        }
        let kinds: Vec<&str> = r.then.iter().map(|a| a.kind()).collect();
        eprintln!("rules: {name} on {} → {}", r.on.kind, kinds.join(", "));
        let firing = Firing {
            rule: name.clone(),
            trigger: r.on.kind.clone(),
            data,
            actions: r.then.clone(),
            cause: {
                cause.push(name.clone());
                cause
            },
        };
        self.remember(Fired {
            rule: name,
            trigger: firing.trigger.clone(),
            cause: firing.cause.clone(),
            error: None,
        });
        Some(Out::Fire(firing))
    }
}

//! `spectra rules explain`: why things are as they are.

use serde_json::Value;
use spectra_core::model::Mode;

use super::{Engine, eval, schedule};

impl Engine {
    /// Each mode with its state (what it sets, its condition now and its
    /// next change), each setting with the mode that sets it, the last
    /// firings.
    pub fn explain(&self) -> Value {
        let resolved = self.resolved();
        let active = self.active();
        let active: Vec<&Mode> = active.iter().collect();
        let local = self.now();
        let modes: Vec<Value> = self
            .c
            .modes
            .iter()
            .zip(&self.modes)
            .enumerate()
            .map(|(i, (m, s))| {
                // Each setting the mode holds: where it comes from, and
                // whether it is the value in force now (on, and it wins).
                let set: Vec<Value> = m
                    .def
                    .set
                    .iter()
                    .map(|(k, v)| {
                        let wins = resolved
                            .get(k)
                            .is_some_and(|(_, by)| by.as_ref() == Some(&m.mode));
                        serde_json::json!({
                            "key": k,
                            "value": v,
                            "source": m.set_sources.get(k).unwrap_or(&m.source),
                            "in_force": s.active && wins,
                            // A random value's pick, rolled when, next roll.
                            "pick": self.pick_json(i, k),
                        })
                    })
                    .collect();
                serde_json::json!({
                    "name": m.mode.name(),
                    "on": s.active,
                    "manual": s.manual,
                    "pending": s.pending.map(|(to, _)| to),
                    "source": m.source,
                    "priority": m.def.priority,
                    "hidden": m.def.hidden,
                    // The condition in words with each part's truth now.
                    "while": m.def.active_while.as_ref().map(|c| eval::describe(c, &self.leaves, &active, local)),
                    // When its condition flips next (a mode on the clock).
                    "next": m.def.active_while.as_ref()
                        .filter(|c| schedule::uses_clock(Some(c)))
                        .and_then(|c| self.next_flip(c, local))
                        .map(|f| f.to_json(local)),
                    "set": set,
                })
            })
            .collect();
        let rules: Vec<Value> = self
            .c
            .rules
            .iter()
            .map(|r| serde_json::json!({ "name": r.rule.name, "source": r.source, "enable": r.rule.enable }))
            .collect();
        let settings: serde_json::Map<String, Value> = resolved
            .into_iter()
            .map(|(k, (v, by))| (k, serde_json::json!({ "value": v, "by": by })))
            .collect();
        let paused: Vec<&str> = self
            .c
            .rules
            .iter()
            .zip(&self.rules)
            .filter(|(_, s)| s.paused)
            .map(|(r, _)| r.rule.name.as_str())
            .collect();
        let next_change = self.next_change(local).map(|(m, f)| {
            let mut v = f.to_json(local);
            v["mode"] = Value::from(m.name());
            v
        });
        serde_json::json!({
            "next_change": next_change,
            "modes": modes,
            "rules": rules,
            "settings": settings,
            "firings": self.history,
            "paused": paused,
            "privacy": self.c.privacy,
            "share_privacy": self.c.share.as_ref().map(|_| self.share_info()),
        })
    }
}

//! The checks against the registry: what is left out, and why.

use serde_json::Value;
use spectra_core::model::Mode;
use spectra_core::reactions::Registry;

use super::CRule;
use crate::model::{Action, Cond, Rule, Trigger};

pub(super) fn check_setting(key: &str, v: &Value, reg: &Registry) -> Result<(), String> {
    let s = reg
        .settings
        .iter()
        .find(|s| s.key == key)
        .ok_or_else(|| format!("unknown setting {key:?}"))?;
    // A random value: each choice must be a value of the setting (136).
    match crate::model::Random::of(v) {
        Some(r) => r
            .map_err(|e| format!("{key}: {e}"))?
            .values
            .iter()
            .try_for_each(|c| (s.check)(c).map_err(|e| format!("{key}: random choice {c}: {e}"))),
        None => (s.check)(v).map_err(|e| format!("{key}: {e}")),
    }
}

pub fn check_cond(c: &Cond, reg: &Registry) -> Result<(), String> {
    let mut all = Vec::new();
    c.walk(&mut all);
    for c in all {
        if let Cond::Feature { kind, params } = c {
            let (k, _) = reg
                .conditions
                .iter()
                .find(|(k, _)| k.kind == kind)
                .ok_or_else(|| format!("unknown condition {kind:?}"))?;
            (k.check)(params).map_err(|e| format!("{kind}: {e}"))?;
        }
    }
    Ok(())
}

pub(super) fn check_action(a: &Action, reg: &Registry) -> Result<(), String> {
    match a {
        Action::Feature { kind, params } => {
            let k = reg
                .actions
                .iter()
                .find(|k| k.kind == kind)
                .ok_or_else(|| format!("unknown action {kind:?}"))?;
            (k.check)(params).map_err(|e| format!("{kind}: {e}"))
        }
        Action::Run(c) if c.program.is_empty() => Err("run: program is empty".into()),
        Action::Run(c) if c.timeout_ms == 0 || c.timeout_ms > 600_000 => {
            Err("run: timeout_ms must be 1-600000".into())
        }
        _ => Ok(()),
    }
}

fn check_trigger(t: &Trigger, reg: &Registry) -> Result<(), String> {
    match t.kind.as_str() {
        "mode.start" | "mode.stop" => match &t.params {
            Value::Null => Ok(()),
            Value::String(s) => Mode::parse(s).map(|_| ()),
            p => Err(format!("{}: expected a mode name, got {p}", t.kind)),
        },
        "daemon.start" if t.params.is_null() => Ok(()),
        "daemon.start" => Err("daemon.start takes no params".into()),
        kind => {
            let (k, _) = reg
                .triggers
                .iter()
                .find(|(k, _)| k.kind == kind)
                .ok_or_else(|| format!("unknown trigger {kind:?}"))?;
            (k.check)(&t.params).map_err(|e| format!("{kind}: {e}"))
        }
    }
}

pub(super) fn check_rule(r: &Rule, reg: &Registry, before: &[CRule]) -> Result<(), String> {
    if r.name.is_empty() {
        return Err("a rule needs a name".into());
    }
    if before.iter().any(|b| b.rule.name == r.name) {
        return Err("a rule of this name came before".into());
    }
    check_trigger(&r.on, reg)?;
    r.when.iter().try_for_each(|c| check_cond(c, reg))?;
    r.then.iter().try_for_each(|a| check_action(a, reg))
}

/// Sun times need `[reactions] location` (136).
pub(super) fn check_sun(c: &Cond, located: bool) -> Result<(), String> {
    let mut all = Vec::new();
    c.walk(&mut all);
    let sun = all.iter().any(|c| match c {
        Cond::Time { from, to } => from.needs_sun() || to.needs_sun(),
        _ => false,
    });
    if sun && !located {
        return Err("sunrise/sunset need [reactions] location = \"lat,lon\" (computed on this machine, never looked up)".into());
    }
    Ok(())
}

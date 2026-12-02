//! Config + presets + the features' registry → the modes and rules the
//! engine runs. Lenient (094): what does not check is left out with a
//! warning; nothing here fails the config.

use std::collections::{BTreeMap, BTreeSet};

use serde_json::Value;
use spectra_core::model::Mode;
use spectra_core::reactions::Registry;

use crate::model::{Action, Cond, ModeDef, Raw, Reactions, Rule};
use crate::presets;

mod check;
mod privacy;
pub mod share;
pub use check::check_cond;
use check::{check_action, check_rule, check_setting, check_sun};

/// The reactions part of the config file.
#[derive(Clone, Copy)]
pub struct Source<'a> {
    pub reactions: &'a Reactions,
    pub modes: &'a BTreeMap<Mode, Raw<ModeDef>>,
    pub rules: &'a [Raw<Rule>],
    /// `[privacy.share]` (130).
    pub share: &'a crate::model::SharePrivacy,
    /// The user's `rules.d` files (path, contents).
    pub user: &'a [(String, crate::user::UserFile)],
}

/// The core's own trigger kinds.
pub const CORE_TRIGGERS: [(&str, &str); 3] = [
    (
        "mode.start",
        "A mode starts (params: its name, or none for any)",
    ),
    (
        "mode.stop",
        "A mode stops (params: its name, or none for any)",
    ),
    ("daemon.start", "The daemon started or reloaded its config"),
];

/// The core's own condition kinds.
pub const CORE_CONDITIONS: [(&str, &str); 6] = [
    ("mode", "The mode is on (a mode name)"),
    ("not", "The condition does not hold"),
    ("any", "One of the conditions holds (a list)"),
    ("all", "Every condition holds (a list)"),
    (
        "time",
        "The local time is in [from, to): \"06:00-11:00\", \"11:00-sunset\", \"sunset-30m-06:00\" (across midnight when to < from; a `days` beside it in `all` is the day the window started; sun times need [reactions] location)",
    ),
    ("days", "Today is one of these ([\"mon\" … \"sun\"])"),
];

/// The core's own action kinds.
pub const CORE_ACTIONS: [(&str, &str); 6] = [
    ("mode.on", "Turn a mode on, as `spectra mode <name> on`"),
    ("mode.off", "Turn a mode off, as `spectra mode <name> off`"),
    ("mode.auto", "Give a mode back to its condition"),
    (
        "run",
        "Start a program: { program, args, env, cwd, timeout_ms, wait }; no shell",
    ),
    ("notify", "A notification from Spectra: { title, body }"),
    ("delay", "Wait this many ms before the next action"),
];

pub struct CMode {
    pub mode: Mode,
    pub def: ModeDef,
    /// `preset gaming`, `config`, `preset sharing + config`.
    pub source: String,
    /// Where a setting comes from when not from the mode's own `set`.
    pub set_sources: BTreeMap<String, String>,
}

pub struct CRule {
    pub rule: Rule,
    pub source: String,
}

pub struct Compiled {
    /// In definition order: presets, then the config's own modes by name.
    pub modes: Vec<CMode>,
    pub rules: Vec<CRule>,
    pub registry: Registry,
    /// What was left out; also in `state.config_warnings`.
    pub warnings: Vec<String>,
    /// Hints for `spectra rules check` only (conflicts that still work).
    pub notes: Vec<String>,
    /// Where the config weakens what the sharing preset hides; in every
    /// check, `state.config_warnings` and `explain`.
    pub privacy: Vec<String>,
    /// `[privacy.share]`'s items; `None` without the sharing preset.
    pub share: Option<share::Share>,
    /// `[reactions] location` (lat, lon), for sun times.
    pub location: Option<(f64, f64)>,
}

/// Merges `over` onto `base` key by key; `set` tables merge per setting.
fn merge(base: &mut Value, over: &Value) {
    let (Value::Object(b), Value::Object(o)) = (base, over) else {
        return;
    };
    for (k, v) in o {
        match (b.get_mut(k), k.as_str()) {
            (Some(bv @ Value::Object(_)), "set") => merge(bv, v),
            _ => {
                b.insert(k.clone(), v.clone());
            }
        }
    }
}

pub fn compile(src: Source, registry: Registry) -> Compiled {
    let mut w = Vec::new();
    let location = match src.reactions.location.as_deref() {
        Some(l) => crate::sun::parse_location(l)
            .map_err(|e| w.push(format!("{e}; sun times are off")))
            .ok(),
        None => None,
    };
    let mut tables: Vec<(Mode, Value, String)> = Vec::new();
    for name in &src.reactions.presets {
        let Some(list) = presets::get(name) else {
            w.push(format!(
                "reactions.presets: no preset {name:?} (gaming, sharing, locked)"
            ));
            continue;
        };
        for (m, v) in list {
            if let Ok(mode) = Mode::parse(&m) {
                tables.push((mode, v, format!("preset {name}")));
            }
        }
    }
    let mut share = share::apply(&mut tables, src.share, &registry);
    for (mode, raw) in src.modes {
        match tables.iter_mut().find(|(m, ..)| m == mode) {
            Some((_, v, source)) => {
                merge(v, &raw.value);
                source.push_str(" + config");
            }
            None => tables.push((mode.clone(), raw.value.clone(), "config".into())),
        }
    }
    // The user's files add; what the config defines is locked (127, you).
    for (path, file) in src.user {
        for (mode, raw) in &file.modes {
            match tables.iter().find(|(m, ..)| m == mode) {
                Some((_, _, s)) if s.starts_with("user: ") => w.push(format!(
                    "{path}: modes.{mode}: defined before in {}; left out",
                    &s[6..]
                )),
                Some(_) => w.push(format!(
                    "{path}: modes.{mode} is managed by config; left out"
                )),
                None => tables.push((mode.clone(), raw.value.clone(), format!("user: {path}"))),
            }
        }
    }
    let mut modes = Vec::new();
    for (mode, v, source) in tables {
        let at = match source.strip_prefix("user: ") {
            Some(p) => format!("{p}: modes.{mode}"),
            None => format!("modes.{mode}"),
        };
        let mut def: ModeDef = match serde_json::from_value(v) {
            Ok(d) => d,
            Err(e) => {
                w.push(format!("{at}: {e}; left out"));
                continue;
            }
        };
        if let Some(c) = &def.active_while
            && let Err(e) = check_cond(c, &registry).and_then(|_| check_sun(c, location.is_some()))
        {
            w.push(format!("{at}.active_while: {e}; mode left out"));
            continue;
        }
        def.set.retain(|k, v| match check_setting(k, v, &registry) {
            Ok(()) => true,
            Err(e) => {
                w.push(format!("{at}.set: {e}; left out"));
                false
            }
        });
        for (list, what) in [
            (&mut def.on_start, "on_start"),
            (&mut def.on_stop, "on_stop"),
        ] {
            list.retain(|a| match check_action(a, &registry) {
                Ok(()) => true,
                Err(e) => {
                    w.push(format!("{at}.{what}: {e}; left out"));
                    false
                }
            });
        }
        modes.push(CMode {
            mode,
            def,
            source,
            set_sources: BTreeMap::new(),
        });
    }
    let mut soft = Vec::new();
    for s in &registry.mode_sets {
        match modes.iter_mut().find(|m| m.mode == s.mode) {
            Some(m) if !m.def.set.contains_key(s.key) => {
                m.def.set.insert(s.key.into(), s.value.clone());
                m.set_sources.insert(s.key.into(), s.source.clone());
            }
            Some(_) => {}
            None => soft.push(format!(
                "{}: mode {:?} is not defined; resolved at runtime",
                s.source,
                s.mode.name()
            )),
        }
    }
    let mut rules: Vec<CRule> = Vec::new();
    let user = src.user.iter().flat_map(|(p, f)| {
        f.rules
            .iter()
            .enumerate()
            .map(move |(i, r)| (format!("{p}: rules[{i}]"), format!("user: {p}"), r))
    });
    let config = src
        .rules
        .iter()
        .enumerate()
        .map(|(i, r)| (format!("rules[{i}]"), "config".to_string(), r));
    for (at, source, raw) in config.chain(user) {
        let rule: Rule = match serde_json::from_value(raw.value.clone()) {
            Ok(r) => r,
            Err(e) => {
                w.push(format!("{at}: {e}; left out"));
                continue;
            }
        };
        let name = rule.name.clone();
        let locked = rules
            .iter()
            .any(|r| r.rule.name == name && r.source == "config");
        if source != "config" && locked {
            w.push(format!("{at} {name:?} is managed by config; left out"));
            continue;
        }
        let sun = rule
            .when
            .iter()
            .try_for_each(|c| check_sun(c, location.is_some()));
        if let Err(e) = check_rule(&rule, &registry, &rules).and(sun) {
            w.push(format!("{at} {name:?}: {e}; left out"));
            continue;
        }
        rules.push(CRule { rule, source });
    }
    let mut notes = conflicts(&modes, location);
    notes.append(&mut soft);
    let defined: BTreeSet<&Mode> = modes.iter().map(|m| &m.mode).collect();
    for m in referenced(&modes, &rules) {
        if !defined.contains(&m) {
            notes.push(format!(
                "mode {:?} is not defined; resolved at runtime (what names it does nothing until then)",
                m.name()
            ));
        }
    }
    if let Some(s) = &mut share {
        share::finish(s, &modes);
    }
    let privacy = privacy::check(&src.reactions.presets, &modes, &registry, share.as_ref());
    Compiled {
        modes,
        rules,
        registry,
        warnings: w,
        notes,
        privacy,
        share,
        location,
    }
}

/// Every mode the modes and rules name.
fn referenced(modes: &[CMode], rules: &[CRule]) -> BTreeSet<Mode> {
    let mut out = BTreeSet::new();
    let mut conds: Vec<&Cond> = Vec::new();
    let mut actions: Vec<&Action> = Vec::new();
    for m in modes {
        if let Some(c) = &m.def.active_while {
            c.walk(&mut conds);
        }
        actions.extend(m.def.on_start.iter().chain(&m.def.on_stop));
    }
    for r in rules {
        r.rule.when.iter().for_each(|c| c.walk(&mut conds));
        actions.extend(&r.rule.then);
        if let (true, Some(Ok(m))) = (
            r.rule.on.kind.starts_with("mode."),
            r.rule.on.params.as_str().map(Mode::parse),
        ) {
            out.insert(m);
        }
    }
    for c in conds {
        if let Cond::Mode(m) = c {
            out.insert(m.clone());
        }
    }
    for a in actions {
        if let Action::ModeSet { mode, .. } = a {
            out.insert(mode.clone());
        }
    }
    out
}

/// Equal-priority modes that set one setting to different values and can
/// be on at once (schedule slots that never overlap are no conflict).
fn conflicts(modes: &[CMode], location: Option<(f64, f64)>) -> Vec<String> {
    let mut out = Vec::new();
    for (i, a) in modes.iter().enumerate() {
        for b in &modes[i + 1..] {
            if a.def.priority != b.def.priority {
                continue;
            }
            if let (Some(x), Some(y)) = (&a.def.active_while, &b.def.active_while)
                && !crate::engine::schedule::may_overlap(x, y, location)
            {
                continue;
            }
            for (k, v) in &a.def.set {
                if b.def.set.get(k).is_some_and(|bv| bv != v) {
                    out.push(format!(
                        "modes {} and {} (both priority {}) set {k} differently; {} wins",
                        a.mode, b.mode, a.def.priority, b.mode
                    ));
                }
            }
        }
    }
    out
}

#[cfg(test)]
mod tests;

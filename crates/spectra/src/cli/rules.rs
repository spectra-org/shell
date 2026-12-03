//! `spectra rules …` (127): the reactions in use (`list`, `check`, read
//! from the config like the daemon does) and, from the daemon, `explain`.

use std::path::{Path, PathBuf};

mod explain;

use clap::Subcommand;
use serde_json::{Value, json};
use spectra_rules::Compiled;
use spectra_rules::compile::{CORE_ACTIONS, CORE_CONDITIONS, CORE_TRIGGERS};

#[derive(Subcommand)]
pub enum RulesCmd {
    /// The modes and rules in use, with where each comes from.
    List {
        #[arg(long)]
        json: bool,
        /// Every trigger, condition, action and setting kind instead.
        #[arg(long)]
        kinds: bool,
    },
    /// Load a config file's reactions: what is left out, and conflicts.
    Check {
        /// Default: the config file the daemon reads.
        path: Option<PathBuf>,
    },
    /// From the daemon: why each mode is on or off, which mode sets each
    /// setting, the last rule firings.
    Explain {
        /// Only this mode, setting or rule.
        name: Option<String>,
        #[arg(long)]
        json: bool,
    },
}

/// `list` and `check`: no daemon needed.
pub fn run_offline(cmd: RulesCmd) -> anyhow::Result<()> {
    match cmd {
        RulesCmd::List { json, kinds } => {
            let c = load(None)?;
            let v = if kinds { kinds_json(&c) } else { list_json(&c) };
            if json {
                println!("{}", serde_json::to_string_pretty(&v)?);
            } else if kinds {
                print_kinds(&v);
            } else {
                print_list(&c);
            }
        }
        RulesCmd::Check { path } => {
            let c = load(path.as_deref())?;
            for n in &c.notes {
                eprintln!("note: {n}");
            }
            for w in &c.warnings {
                eprintln!("warning: {w}");
            }
            // Allowed (127, you), but never quietly.
            for p in &c.privacy {
                eprintln!("PRIVACY WARNING: {p}");
            }
            anyhow::ensure!(
                c.warnings.is_empty(),
                "{} left out of the reactions",
                c.warnings.len()
            );
            println!(
                "reactions ok: {} modes, {} rules",
                c.modes.len(),
                c.rules.len()
            );
        }
        RulesCmd::Explain { .. } => unreachable!("needs the daemon"),
    }
    Ok(())
}

fn load(path: Option<&Path>) -> anyhow::Result<Compiled> {
    let cfg = match path.map(PathBuf::from).or_else(crate::config::path) {
        Some(p) => crate::config::load_from(&p)?,
        None => Default::default(),
    };
    crate::features::compiled(cfg)
}

fn list_json(c: &Compiled) -> Value {
    let modes: serde_json::Map<String, Value> = c
        .modes
        .iter()
        .map(|m| {
            let mut v = serde_json::to_value(&m.def).unwrap_or_default();
            v["source"] = json!(m.source);
            v["set_sources"] = json!(m.set_sources);
            (m.mode.name().to_string(), v)
        })
        .collect();
    let rules: Vec<Value> = c
        .rules
        .iter()
        .map(|r| {
            let mut v = serde_json::to_value(&r.rule).unwrap_or_default();
            v["source"] = json!(r.source);
            v
        })
        .collect();
    // The sharing preset's items: what a share hides (the docs site shows them).
    let items = spectra_rules::presets::items();
    json!({ "modes": modes, "rules": rules, "items": items, "warnings": c.warnings, "privacy": c.privacy })
}

fn print_list(c: &Compiled) {
    println!("modes (later wins at equal priority):");
    for m in &c.modes {
        let when = m
            .def
            .active_while
            .as_ref()
            .map(|c| format!("  while {}", c.to_value()))
            .unwrap_or_default();
        let hand = if m.def.manual { "" } else { "  (not by hand)" };
        println!(
            "  {}  priority {}  [{}]{when}{hand}",
            m.mode, m.def.priority, m.source
        );
        for (k, v) in &m.def.set {
            let from = m
                .set_sources
                .get(k)
                .map(|s| format!("  ({s})"))
                .unwrap_or_default();
            println!("    set {k} = {v}{from}");
        }
    }
    println!("rules:");
    for r in &c.rules {
        let then: Vec<&str> = r.rule.then.iter().map(|a| a.kind()).collect();
        let off = if r.rule.enable { "" } else { "  (off)" };
        println!(
            "  {}  on {}  → {}{off}",
            r.rule.name,
            serde_json::to_value(&r.rule.on).unwrap_or_default(),
            then.join(", ")
        );
    }
    for w in &c.warnings {
        eprintln!("warning: {w}");
    }
    for p in &c.privacy {
        eprintln!("PRIVACY WARNING: {p}");
    }
}

fn kinds_json(c: &Compiled) -> Value {
    let core = |list: &[(&str, &str)]| -> Vec<Value> {
        list.iter()
            .map(|(k, d)| json!({ "kind": k, "doc": d, "source": "core" }))
            .collect()
    };
    let info = |k: &spectra_core::reactions::KindInfo| json!({ "kind": k.kind, "doc": k.doc, "params": (k.schema)() });
    let r = &c.registry;
    let mut triggers = core(&CORE_TRIGGERS);
    triggers.extend(r.triggers.iter().map(|(k, _)| info(k)));
    let mut conditions = core(&CORE_CONDITIONS);
    conditions.extend(r.conditions.iter().map(|(k, _)| info(k)));
    let mut actions = core(&CORE_ACTIONS);
    actions.extend(r.actions.iter().map(info));
    let settings: Vec<Value> = r
        .settings
        .iter()
        .map(|s| json!({ "kind": s.key, "doc": s.doc, "default": s.default }))
        .collect();
    json!({ "triggers": triggers, "conditions": conditions, "actions": actions, "settings": settings })
}

fn print_kinds(v: &Value) {
    for group in ["triggers", "conditions", "actions", "settings"] {
        println!("{group}:");
        for k in v[group].as_array().into_iter().flatten() {
            let default = k
                .get("default")
                .map(|d| format!(" (default {d})"))
                .unwrap_or_default();
            println!(
                "  {:<16} {}{default}",
                k["kind"].as_str().unwrap_or(""),
                k["doc"].as_str().unwrap_or("")
            );
        }
    }
}

pub async fn explain(path: &Path, name: Option<String>, json: bool) -> anyhow::Result<()> {
    let line = super::game::request(path, json!({"type": "rules_explain"}), "rules").await?;
    let mut v: Value = serde_json::from_str(&line)?;
    if let Some(o) = v.as_object_mut() {
        o.remove("type");
    }
    if let Some(n) = &name {
        filter(&mut v, n);
    }
    if json {
        println!("{}", serde_json::to_string_pretty(&v)?);
        return Ok(());
    }
    print!("{}", explain::render(&v));
    Ok(())
}

/// Keeps only what concerns the mode, setting or rule `n`.
fn filter(v: &mut Value, n: &str) {
    if let Some(m) = v["modes"].as_array_mut() {
        m.retain(|m| {
            m["name"] == n
                || m["set"]
                    .as_array()
                    .is_some_and(|s| s.iter().any(|s| s["key"] == n))
        });
    }
    if let Some(r) = v["rules"].as_array_mut() {
        r.retain(|r| r["name"] == n);
    }
    if let Some(s) = v["settings"].as_object_mut() {
        s.retain(|k, s| k == n || s["by"] == n);
    }
    if let Some(f) = v["firings"].as_array_mut() {
        f.retain(|f| {
            f["rule"] == n
                || f["cause"]
                    .as_array()
                    .is_some_and(|c| c.iter().any(|c| c == n))
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn explain_filter_keeps_what_concerns_the_name() {
        let mut v = json!({
            "modes": [{"name": "gaming"}, {"name": "meeting"}],
            "settings": {"idle.hold": {"by": "meeting"}, "stats.panel": {"by": null}},
            "firings": [{"rule": "a", "cause": ["a"]}, {"rule": "b", "cause": ["meeting", "b"]}],
        });
        filter(&mut v, "meeting");
        assert_eq!(v["modes"], json!([{"name": "meeting"}]));
        assert_eq!(v["settings"].as_object().unwrap().len(), 1);
        assert_eq!(v["firings"].as_array().unwrap().len(), 1);
    }

    #[test]
    fn kinds_list_the_core_and_the_features() {
        let c = crate::features::compiled(Default::default()).unwrap();
        let v = kinds_json(&c);
        let kinds = |g: &str| -> Vec<String> {
            v[g].as_array()
                .unwrap()
                .iter()
                .map(|k| k["kind"].as_str().unwrap().to_string())
                .collect()
        };
        assert!(kinds("triggers").contains(&"mode.start".to_string()));
        assert!(kinds("conditions").contains(&"game.active".to_string()));
        assert!(kinds("actions").contains(&"run".to_string()));
        assert!(kinds("settings").contains(&"idle.hold".to_string()));
        let l = list_json(&c);
        assert_eq!(l["modes"]["gaming"]["source"], "preset gaming");
        assert_eq!(
            l["modes"]["sharing"]["set_sources"]["idle.hold"],
            "config: idle.except_modes"
        );
        // What a share hides, for the docs site's mode switch.
        assert_eq!(l["items"]["passwords"]["label"], "Passwords");
    }
}

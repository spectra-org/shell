//! Reads one `[plugins.<name>]`: its folder's `plugin.toml` (or the
//! config's `exec` alone), its program and its look, where it is placed and
//! what of it should run. Starting it is the loop's (`live`).

use std::collections::HashSet;
use std::path::{Path, PathBuf};

use spectra_core::model::{CustomMode, Health, PluginStatus, QmlPlugin};

use crate::config::PluginEntry;
use crate::health::backoff::Backoff;
use crate::log::PluginLog;
use crate::manifest::{Manifest, Problem, parse_api};
use crate::program::{self, Program};
use crate::qml;
use crate::settings::{self, Schema};

/// A `[plugins.<name>]` as the registry and the loop take it.
pub struct Loaded {
    pub status: PluginStatus,
    pub log: PluginLog,
    /// Its program, to start (it should run now).
    pub program: Option<Program>,
    /// The api its `plugin.toml` asks for (a running program's `hello` again).
    pub api: Option<(u32, u32)>,
    /// Its look, to hand to the shell (enabled, placed, every check passed).
    pub look: Option<QmlPlugin>,
    /// Its `[[commands]]`, its folder and checked settings (an `exec` command
    /// runs there with them).
    pub commands: Vec<crate::commands::CommandSpec>,
    pub dir: PathBuf,
    pub settings: serde_json::Value,
}

/// Placed: a `plugin:<name>` bar entry (drawn by its look's bar slot or
/// from its program's value), or a look's widget with `[plugins.<name>.widget]`.
fn placed(
    name: &str,
    m: Option<&Manifest>,
    has_program: bool,
    e: &PluginEntry,
    entries: &HashSet<String>,
) -> bool {
    let look = |s: &str| m.is_some_and(|m| m.look.contains_key(s));
    (entries.contains(&format!("plugin:{name}")) && (has_program || look("bar")))
        || (look("widget") && e.widget.is_some())
}

pub fn read(name: &str, e: &PluginEntry, entries: &HashSet<String>, log_dir: &Path) -> Loaded {
    let src = e.src.clone().unwrap_or_default();
    let dir = PathBuf::from(&src);
    let log = PluginLog::open(log_dir, name);
    let status = PluginStatus {
        name: name.to_string(),
        source: src.clone(),
        placed: entries.contains(&format!("plugin:{name}")),
        slots: vec!["bar".into()],
        max_tries: Backoff::max_tries(),
        log: log.path().display().to_string(),
        ..Default::default()
    };
    let mut out = Loaded {
        status,
        log,
        program: None,
        api: None,
        look: None,
        commands: Vec::new(),
        dir: dir.clone(),
        settings: serde_json::Value::Null,
    };
    let fail = |mut out: Loaded, p: Problem| {
        out.log.line(&format!("not loaded: {}", p.reason));
        out.status.health = p.health;
        out.status.reason = p.reason;
        out
    };
    // The config's `exec` alone needs no folder.
    let has_toml = dir.join("plugin.toml").is_file();
    let m = if has_toml || e.exec.is_none() {
        match Manifest::read(&dir, name) {
            Ok(m) => Some(m),
            Err(p) => return fail(out, p),
        }
    } else {
        None
    };
    // The declared settings: the plugin gets the checked values, defaults
    // filled in; Settings gets the rows.
    let applied = settings::apply(
        m.as_ref().map_or(&Schema::new(), |m| &m.settings),
        &e.settings,
    );
    for why in &applied.errors {
        out.log
            .line(&format!("settings: {why} (the default is used)"));
    }
    out.settings = serde_json::to_value(&applied.values).unwrap_or_default();
    let e = &PluginEntry {
        settings: applied.values,
        ..e.clone()
    };
    out.status.settings = applied.rows;
    out.commands = m.as_ref().map(|m| m.commands.clone()).unwrap_or_default();
    let prog = program::resolve(name, e, m.as_ref(), m.as_ref().map(|_| dir.as_path()));
    let status = &mut out.status;
    status.program = prog.as_ref().map(|p| p.cfg.mode);
    status.look = m.as_ref().is_some_and(|m| !m.look.is_empty());
    if let Some(m) = &m {
        status.api = Some(m.api.clone());
        status.version = m.version.clone();
        status.description = m.description.clone();
        out.api = parse_api(&m.api);
        if !m.look.is_empty() {
            status.slots = m.look.keys().cloned().collect();
        }
    }
    status.detail = [
        m.as_ref().map(|m| format!("v{}", m.version)),
        prog.as_ref().map(Program::describe),
    ]
    .into_iter()
    .flatten()
    .collect::<Vec<_>>()
    .join(" · ");
    if let Some(p) = &prog {
        status.source = p.source.clone();
    }
    status.placed = placed(name, m.as_ref(), prog.is_some(), e, entries);
    if !status.placed && entries.contains(&format!("plugin:{name}")) {
        status.reason = "placed in the bar, but it has no bar slot and no program".into();
    }
    if !e.enable {
        out.status.reason = "enable = false".into();
        return out;
    }
    if let Some(m) = m.as_ref().filter(|m| !m.look.is_empty()) {
        match qml::check(m, &dir, e, 0) {
            Ok(q) if out.status.placed => out.look = Some(q),
            Ok(_) => {}
            Err(p) => return fail(out, p),
        }
    }
    let runs = |p: &Program| p.cfg.mode == CustomMode::Running && !p.cfg.on_demand;
    if let Some(p) = prog.filter(|p| out.status.placed || runs(p)) {
        out.program = Some(p);
    }
    if out.look.is_some() || out.program.is_some() {
        out.status.health = Health::Starting;
        let v = m.as_ref().map_or(String::new(), |m| {
            format!(" v{} (api {})", m.version, m.api)
        });
        out.log.line(&format!("loading{v}"));
    }
    out
}

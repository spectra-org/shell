//! Tier 3, process plugins: a long-running program of the user's that
//! speaks JSON lines on its stdin and stdout (docs/plugins/protocol.md).

pub mod launch;
mod messages;
pub mod proto;
pub mod runner;
pub mod wire;

use std::sync::Arc;

use spectra_core::model::{Health, PluginKind, PluginOp, PluginStatus};
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::mpsc::{self, UnboundedSender};

use crate::config::PluginEntry;
use crate::health::Reporter;
use crate::health::backoff::Backoff;
use crate::log::PluginLog;
use crate::ports::spawn::Spawner;
use crate::registry::Registry;
use proto::Msg;
use runner::{Control, ProcRunner};

/// A running process plugin: the loop's line to its runner.
pub struct Handle {
    pub ctl: UnboundedSender<Control>,
}

/// What `register` needs from the loop.
pub struct Ctx<'a> {
    pub spawner: &'a Arc<dyn Spawner>,
    pub log_dir: &'a std::path::Path,
    pub reporter: Reporter,
    pub placed: bool,
    pub sharing: bool,
}

/// Registers `[plugins.<name>]` if it is a process plugin and starts it
/// when it should run. `None`: not one (left to the other tiers);
/// `Some(None)`: registered, not running.
pub fn register(
    reg: &mut Registry,
    name: &str,
    e: &PluginEntry,
    cx: Ctx<'_>,
) -> Option<Option<(Handle, JoinHandle<()>)>> {
    let launch = launch::resolve(name, e)?;
    let log = PluginLog::open(cx.log_dir, name);
    let mut s = PluginStatus {
        name: name.to_string(),
        kind: PluginKind::Process,
        slots: vec!["bar".into()],
        placed: cx.placed,
        max_tries: Backoff::max_tries(),
        log: log.path().display().to_string(),
        ..Default::default()
    };
    let l = match launch {
        Ok(l) => l,
        Err(why) => {
            s.health = Health::Stopped;
            s.reason = why;
            reg.add(s);
            return Some(None);
        }
    };
    s.source = l.source.clone();
    s.detail = format!(
        "{}{}",
        l.argv.join(" "),
        if l.on_demand { " · on demand" } else { "" }
    );
    s.api = l.api.map(|(a, b)| format!("{a}.{b}"));
    let run = e.enable && (cx.placed || !l.on_demand);
    s.health = if run { Health::Starting } else { Health::Off };
    reg.add(s);
    if !run {
        return Some(None);
    }
    let (ctl, crx) = mpsc::unbounded_channel();
    let r = ProcRunner {
        launch: l,
        settings: serde_json::to_value(&e.settings).unwrap_or_default(),
        sharing: cx.sharing,
        spawner: cx.spawner.clone(),
        log,
        report: cx.reporter,
    };
    let task = spectra_core::rt::spawn(r.run(crx));
    Some(Some((Handle { ctl }, task)))
}

/// A client's op on a process plugin: the clicks, the menu and a pick go
/// to the plugin as messages (a pick by its row's `id`, kept here).
pub fn op(h: &Handle, reg: &Registry, op: PluginOp, name: &str, row: Option<usize>) {
    let msg = match op {
        PluginOp::Click => Msg::Click("left"),
        PluginOp::RightClick => Msg::Click("right"),
        PluginOp::MiddleClick => Msg::Click("middle"),
        PluginOp::ScrollUp => Msg::Scroll("up"),
        PluginOp::ScrollDown => Msg::Scroll("down"),
        PluginOp::Menu => Msg::Open,
        PluginOp::Pick => match row.and_then(|r| reg.exec(name, r)) {
            Some(id) => Msg::Pick(id),
            None => return eprintln!("plugins: {name}: no menu row {row:?}"),
        },
        PluginOp::Restart => {
            let _ = h.ctl.send(Control::Restart);
            return;
        }
        // Log: handled by the loop for every kind; the rest are QML plugins'.
        PluginOp::Log
        | PluginOp::Loaded
        | PluginOp::Failed
        | PluginOp::Run
        | PluginOp::Stream
        | PluginOp::Stop
        | PluginOp::LogLine => return,
    };
    let _ = h.ctl.send(Control::Send(msg));
}

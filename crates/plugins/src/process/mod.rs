//! Running programs: a plugin's program in `running` mode, which speaks
//! JSON lines on its stdin and stdout (docs/plugins/protocol.md).

pub mod launch;
mod messages;
pub mod proto;
pub mod runner;
pub mod wire;

use std::sync::Arc;

use spectra_core::model::PluginOp;
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::mpsc::{self, UnboundedSender};

use crate::health::Reporter;
use crate::log::PluginLog;
use crate::ports::spawn::Spawner;
use crate::registry::Registry;
use launch::Launch;
use proto::Msg;
use runner::{Control, ProcRunner};

/// A running program: the loop's line to its runner.
pub struct Handle {
    pub ctl: UnboundedSender<Control>,
}

/// What `start` needs from the loop.
pub struct Ctx<'a> {
    pub spawner: &'a Arc<dyn Spawner>,
    pub log: PluginLog,
    pub reporter: Reporter,
    pub sharing: bool,
}

/// Starts a running program.
pub fn start(launch: Launch, settings: serde_json::Value, cx: Ctx<'_>) -> (Handle, JoinHandle<()>) {
    let (ctl, crx) = mpsc::unbounded_channel();
    let r = ProcRunner {
        launch,
        settings,
        sharing: cx.sharing,
        spawner: cx.spawner.clone(),
        log: cx.log,
        report: cx.reporter,
    };
    (Handle { ctl }, spectra_core::rt::spawn(r.run(crx)))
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
        | PluginOp::Send
        | PluginOp::Command
        | PluginOp::Window
        | PluginOp::Loaded
        | PluginOp::Failed
        | PluginOp::Run
        | PluginOp::Stream
        | PluginOp::Stop
        | PluginOp::LogLine => return,
    };
    let _ = h.ctl.send(Control::Send(msg));
}

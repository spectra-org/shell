//! A client's ask on an `interval` or `stream` program: a click, the menu,
//! a menu row. Each runs on its own task; the program then runs again
//! (`Refresh`) so the bar follows at once.

use std::sync::Arc;

use spectra_core::model::PluginOp;

use crate::command::runner::Control;
use crate::command::{menu as rows, oneshot};
use crate::health::{Report, Reporter};
use crate::live::Module;
use crate::log::PluginLog;
use crate::ports::spawn::Spawner;
use crate::program::Program;

fn command(m: &Module, op: PluginOp) -> Option<String> {
    let c = &m.prog.cfg;
    match op {
        PluginOp::Click => c.on_click.clone(),
        PluginOp::RightClick => c.on_right_click.clone(),
        PluginOp::MiddleClick => c.on_middle_click.clone(),
        PluginOp::ScrollUp => c.on_scroll_up.clone(),
        PluginOp::ScrollDown => c.on_scroll_down.clone(),
        _ => None,
    }
    .filter(|c| !c.trim().is_empty())
}

pub fn click(spawner: Arc<dyn Spawner>, m: &Module, op: PluginOp) {
    let Some(cmd) = command(m, op) else { return };
    let (prog, log, ctl) = (m.prog.clone(), m.log.clone(), m.ctl.clone());
    let what = op.click_name().unwrap_or("click");
    spectra_core::rt::spawn(async move {
        let _ = oneshot::run(&spawner, &prog, what, &cmd, &log).await;
        let _ = ctl.send(Control::Refresh);
    });
}

async fn load_menu(spawner: &Arc<dyn Spawner>, prog: &Program, log: &PluginLog, report: &Reporter) {
    let Some(cmd) = &prog.cfg.menu else { return };
    if let Ok(out) = oneshot::run(spawner, prog, "menu", cmd, log).await {
        let (rows, execs, bad) = rows::parse(&out);
        for b in bad {
            log.line(&b);
        }
        report.send(Report::Menu { rows, execs });
    }
}

pub fn menu(spawner: Arc<dyn Spawner>, m: &Module, report: Reporter) {
    if m.prog.cfg.menu.is_none() {
        return;
    }
    let (prog, log) = (m.prog.clone(), m.log.clone());
    spectra_core::rt::spawn(async move {
        load_menu(&spawner, &prog, &log, &report).await;
    });
}

/// A menu row's command, then the program and its menu again.
pub fn pick(spawner: Arc<dyn Spawner>, m: &Module, report: Reporter, exec: String) {
    let (prog, log, ctl) = (m.prog.clone(), m.log.clone(), m.ctl.clone());
    spectra_core::rt::spawn(async move {
        let _ = oneshot::run(&spawner, &prog, "menu row", &exec, &log).await;
        let _ = ctl.send(Control::Refresh);
        load_menu(&spawner, &prog, &log, &report).await;
    });
}

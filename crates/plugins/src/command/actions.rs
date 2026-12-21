//! A client's ask on a command module: a click, the menu, a menu row.
//! Each runs on its own task; the module then runs again (`Refresh`) so the
//! bar follows at once.

use std::sync::Arc;

use spectra_core::model::PluginOp;

use crate::command::runner::Control;
use crate::command::{menu as rows, oneshot};
use crate::health::{Report, Reporter};
use crate::ports::spawn::Spawner;
use crate::run::Module;

fn command(m: &Module, op: PluginOp) -> Option<String> {
    let c = &m.cfg;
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
    let (name, log, ctl) = (m.cfg.name.clone(), m.log.clone(), m.ctl.clone());
    let what = op.click_name().unwrap_or("click");
    spectra_core::rt::spawn(async move {
        let _ = oneshot::run(&spawner, &name, what, &cmd, &log).await;
        let _ = ctl.send(Control::Refresh);
    });
}

async fn load_menu(
    spawner: &Arc<dyn Spawner>,
    m: (&str, &str, &crate::log::PluginLog),
    report: &Reporter,
) {
    let (name, cmd, log) = m;
    if let Ok(out) = oneshot::run(spawner, name, "menu", cmd, log).await {
        let (rows, execs, bad) = rows::parse(&out);
        for b in bad {
            log.line(&b);
        }
        report.send(Report::Menu { rows, execs });
    }
}

pub fn menu(spawner: Arc<dyn Spawner>, m: &Module, report: Reporter) {
    let Some(cmd) = m.cfg.menu.clone() else {
        return;
    };
    let (name, log) = (m.cfg.name.clone(), m.log.clone());
    spectra_core::rt::spawn(async move {
        load_menu(&spawner, (&name, &cmd, &log), &report).await;
    });
}

/// A menu row's command, then the module and its menu again.
pub fn pick(spawner: Arc<dyn Spawner>, m: &Module, report: Reporter, exec: String) {
    let (name, log, ctl, menu) = (
        m.cfg.name.clone(),
        m.log.clone(),
        m.ctl.clone(),
        m.cfg.menu.clone(),
    );
    spectra_core::rt::spawn(async move {
        let _ = oneshot::run(&spawner, &name, "menu row", &exec, &log).await;
        let _ = ctl.send(Control::Refresh);
        if let Some(cmd) = menu {
            load_menu(&spawner, (&name, &cmd, &log), &report).await;
        }
    });
}

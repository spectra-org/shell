//! A plugin's launcher commands and window (185) at run time: a command
//! sends its message, runs its line, or asks the shell to open the window,
//! the popout or a pick list; the window's opening goes to the program.

use std::path::PathBuf;

use serde_json::Value;
use spectra_core::model::{CommandAction, CustomModule, PluginOp};

use super::Live;
use crate::command::{actions, oneshot};
use crate::commands::{CommandSpec, Rows};
use crate::health::Reporter;
use crate::log::PluginLog;
use crate::process::{self, proto::Msg};
use crate::program::Program;
use crate::registry::Registry;

/// What a `[plugins.<name>]` brings for its commands.
pub struct Places {
    pub commands: Vec<CommandSpec>,
    pub dir: PathBuf,
    pub settings: Value,
    pub log: PluginLog,
}

impl Live {
    /// Its command `id` (the launcher, a keybind, `spectra plugin run`):
    /// carried out here, or asked of the shell.
    pub fn command(&self, reg: &mut Registry, name: &str, id: &str) {
        let Some(view) = reg.command(name, id).cloned() else {
            eprintln!("plugins: {name}: no command {id:?} now (not running, or not announced yet)");
            if let Some(p) = self.places.get(name) {
                p.log.line(&format!("command {id}: not there now, dropped"));
            }
            return;
        };
        let spec = self
            .places
            .get(name)
            .and_then(|p| p.commands.iter().find(|c| c.id == id));
        match (view.action, spec) {
            (CommandAction::Send, Some(s)) => {
                let data = s.send.clone().unwrap_or(Value::Null);
                self.send(name, Some(data.to_string()));
            }
            (CommandAction::Send, None) => match self.procs.get(name) {
                Some(h) => {
                    let _ = h
                        .ctl
                        .send(process::runner::Control::Send(Msg::Command(id.to_string())));
                }
                None => eprintln!("plugins: {name}: command {id}, but no program runs"),
            },
            (CommandAction::Exec, Some(s)) => {
                self.exec(name, id, s.exec.clone().unwrap_or_default())
            }
            (CommandAction::Rows, Some(s)) => {
                self.rows(reg, name, s.rows.clone());
                reg.ask(name, id, CommandAction::Rows);
            }
            (action, _) => reg.ask(name, id, action),
        }
    }

    /// An `exec` command: a shell line in the folder, with its settings.
    fn exec(&self, name: &str, id: &str, line: String) {
        let Some(p) = self.places.get(name) else {
            return;
        };
        let prog = Program {
            cfg: CustomModule {
                name: name.to_string(),
                ..Default::default()
            },
            dir: Some(p.dir.clone()),
            settings: p.settings.clone(),
            source: String::new(),
        };
        let (sp, log, what) = (self.spawner.clone(), p.log.clone(), format!("command {id}"));
        spectra_core::rt::spawn(async move {
            let _ = oneshot::run(&sp, &prog, &what, &line, &log).await;
        });
    }

    /// A pick list's rows: the program's menu, or another line's rows.
    fn rows(&self, reg: &Registry, name: &str, rows: Option<Rows>) {
        match (rows, self.modules.get(name)) {
            (Some(Rows::Line(line)), Some(m)) => {
                let mut m2 = super::Module {
                    prog: m.prog.clone(),
                    log: m.log.clone(),
                    ctl: m.ctl.clone(),
                };
                m2.prog.cfg.menu = Some(line);
                actions::menu(
                    self.spawner.clone(),
                    &m2,
                    Reporter::new(name, self.tx.clone()),
                );
            }
            _ => self.act(reg, PluginOp::Menu, name, None),
        }
    }

    /// Its window shown or closed: a running program is told.
    pub fn window(&self, name: &str, open: bool) {
        if let Some(h) = self.procs.get(name) {
            let _ = h
                .ctl
                .send(process::runner::Control::Send(Msg::Window(open)));
        }
    }
}

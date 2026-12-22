//! What the loop runs: every plugin's program (the command runner for
//! `interval` and `stream`, the process runner for `running`) and the
//! looks' host; registering, restarting, a look's failure and its messages.
//! Launcher commands and the window: `places`.

mod places;

use std::collections::{HashMap, HashSet};
use std::path::PathBuf;
use std::sync::Arc;

use spectra_core::model::{CustomMode, CustomModule, Health, PluginOp, PluginStatus};
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::mpsc::{self, UnboundedSender};

use crate::command::actions;
use crate::command::runner::{Control, Runner};
use crate::config::Plugins;
use crate::health::backoff::Backoff;
use crate::health::{Report, Reporter};
use crate::load;
use crate::log::PluginLog;
use crate::ports::spawn::Spawner;
use crate::process::{self, launch::Launch, proto::Msg};
use crate::program::Program;
use crate::qml::host::Host;
use crate::registry::Registry;

/// An `interval` or `stream` program: its config, log and control.
pub struct Module {
    pub prog: Program,
    pub log: PluginLog,
    pub ctl: UnboundedSender<Control>,
}

/// A program to start (again): what runs, the api it asked for, its log.
struct Stored {
    prog: Program,
    api: Option<(u32, u32)>,
    log: PluginLog,
}

pub struct Live {
    pub host: Host,
    procs: HashMap<String, process::Handle>,
    modules: HashMap<String, Module>,
    stored: HashMap<String, Stored>,
    tasks: Vec<JoinHandle<()>>,
    spawner: Arc<dyn Spawner>,
    tx: UnboundedSender<(String, Report)>,
    log_dir: PathBuf,
    places: HashMap<String, places::Places>,
}

impl Drop for Live {
    fn drop(&mut self) {
        for t in &self.tasks {
            t.abort();
        }
    }
}

impl Live {
    pub fn new(
        spawner: Arc<dyn Spawner>,
        tx: UnboundedSender<(String, Report)>,
        copies: PathBuf,
        log_dir: PathBuf,
    ) -> Live {
        Live {
            host: Host::new(spawner.clone(), tx.clone(), copies),
            procs: HashMap::new(),
            modules: HashMap::new(),
            stored: HashMap::new(),
            tasks: Vec::new(),
            spawner,
            tx,
            log_dir,
            places: HashMap::new(),
        }
    }

    /// A `[[bar.custom]]`: placed by `custom:<name>` or `plugin:<name>`;
    /// it runs only while placed, whatever its mode.
    pub fn inline(&mut self, reg: &mut Registry, m: CustomModule, placed: &HashSet<String>) {
        let on = placed.contains(&format!("custom:{}", m.name))
            || placed.contains(&format!("plugin:{}", m.name));
        let log = PluginLog::open(&self.log_dir, &m.name);
        let prog = Program::inline(m);
        reg.add(PluginStatus {
            name: prog.cfg.name.clone(),
            program: Some(prog.cfg.mode),
            source: prog.source.clone(),
            detail: prog.describe(),
            slots: vec!["bar".into()],
            placed: on,
            health: if on { Health::Starting } else { Health::Off },
            max_tries: Backoff::max_tries(),
            log: log.path().display().to_string(),
            ..Default::default()
        });
        if on {
            let name = prog.cfg.name.clone();
            self.stored.insert(
                name.clone(),
                Stored {
                    prog,
                    api: None,
                    log,
                },
            );
            self.start(&name, false);
        }
    }

    /// One `[plugins.<name>]`: read, registered, its look handed to the
    /// host and its program started when it should run.
    pub fn register(
        &mut self,
        reg: &mut Registry,
        plugins: &Plugins,
        placed: &HashSet<String>,
        name: &str,
        sharing: bool,
    ) {
        let Some(e) = plugins.get(name) else { return };
        let l = load::read(name, e, placed, &self.log_dir);
        reg.release(name);
        reg.add(l.status);
        reg.set_commands(name, l.commands.iter().map(|c| c.view(name)).collect());
        self.places.insert(
            name.to_string(),
            places::Places {
                commands: l.commands,
                dir: l.dir,
                settings: l.settings,
                log: l.log.clone(),
            },
        );
        let has_program = l.program.is_some();
        if let Some(q) = l.look {
            self.host
                .add(name, e.clone(), q, l.log.clone(), has_program);
        }
        if let Some(prog) = l.program {
            let s = Stored {
                prog,
                api: l.api,
                log: l.log,
            };
            self.stored.insert(name.to_string(), s);
            self.start(name, sharing);
        }
    }

    fn start(&mut self, name: &str, sharing: bool) {
        let Some(s) = self.stored.get(name) else {
            return;
        };
        let reporter = Reporter::new(name, self.tx.clone());
        if s.prog.cfg.mode == CustomMode::Running {
            let cx = process::Ctx {
                spawner: &self.spawner,
                log: s.log.clone(),
                reporter,
                sharing,
            };
            let (h, t) = process::start(Launch::of(&s.prog, s.api), s.prog.settings.clone(), cx);
            self.procs.insert(name.to_string(), h);
            self.tasks.push(t);
            return;
        }
        let (ctl, crx) = mpsc::unbounded_channel();
        let runner = Runner {
            prog: s.prog.clone(),
            spawner: self.spawner.clone(),
            log: s.log.clone(),
            report: reporter,
        };
        self.tasks.push(spectra_core::rt::spawn(runner.run(crx)));
        let m = Module {
            prog: s.prog.clone(),
            log: s.log.clone(),
            ctl,
        };
        self.modules.insert(name.to_string(), m);
    }

    fn stop_program(&mut self, name: &str) {
        if let Some(h) = self.procs.remove(name) {
            let _ = h.ctl.send(process::runner::Control::Stop);
        }
        // Its runner ends when its control goes.
        self.modules.remove(name);
    }

    /// Its look failed to load: the plugin stops as a whole (one health).
    pub fn look_failed(&mut self, reg: &mut Registry, name: &str) {
        if self.stored.contains_key(name) {
            reg.hold(name);
            self.stop_program(name);
        }
    }

    /// Start again, its tries reset; a plugin that isn't running (failed
    /// its checks, gave up at start) is read again.
    pub fn restart(
        &mut self,
        reg: &mut Registry,
        plugins: &Plugins,
        placed: &HashSet<String>,
        name: &str,
        sharing: bool,
    ) {
        let look = self.host.has(name);
        let running = self.procs.contains_key(name) || self.modules.contains_key(name);
        if !look && !running && plugins.contains_key(name) {
            return self.register(reg, plugins, placed, name, sharing);
        }
        reg.release(name);
        if look {
            self.host.op(PluginOp::Restart, name, None, None, None);
        }
        if let Some(h) = self.procs.get(name) {
            let _ = h.ctl.send(process::runner::Control::Restart);
        } else if let Some(m) = self.modules.get(name) {
            let _ = m.ctl.send(Control::Restart);
        } else {
            self.start(name, sharing);
        }
    }

    /// A look's `send(data)`: a message to a running program, or a run of
    /// an `interval` one with it in `SPECTRA_MESSAGE`.
    pub fn send(&self, name: &str, text: Option<String>) {
        let text = text.unwrap_or_else(|| "null".into());
        let data = serde_json::from_str(&text).unwrap_or(serde_json::Value::String(text.clone()));
        if let Some(h) = self.procs.get(name) {
            let _ = h
                .ctl
                .send(process::runner::Control::Send(Msg::Message(data)));
        } else if let Some(m) = self.modules.get(name) {
            let _ = m.ctl.send(Control::Message(data.to_string()));
        } else {
            eprintln!("plugins: {name}: send, but no program runs");
        }
    }

    pub fn sharing(&self, on: bool) {
        for h in self.procs.values() {
            let _ = h.ctl.send(process::runner::Control::Sharing(on));
        }
    }

    pub fn stop_all(&self) {
        for h in self.procs.values() {
            let _ = h.ctl.send(process::runner::Control::Stop);
        }
    }

    /// A click, the menu or a menu row on a program's bar entry.
    pub fn act(&self, reg: &Registry, op: PluginOp, name: &str, row: Option<usize>) {
        if let Some(h) = self.procs.get(name) {
            return process::op(h, reg, op, name, row);
        }
        let Some(m) = self.modules.get(name) else {
            eprintln!("plugins: {name:?} has no program running");
            return;
        };
        let reporter = Reporter::new(name, self.tx.clone());
        let sp = self.spawner.clone();
        match op {
            PluginOp::Restart => {
                let _ = m.ctl.send(Control::Restart);
            }
            PluginOp::Menu => actions::menu(sp, m, reporter),
            PluginOp::Pick => match row.and_then(|r| reg.exec(name, r)) {
                Some(cmd) => actions::pick(sp, m, reporter, cmd),
                None => eprintln!("plugins: {name}: no menu row {row:?}"),
            },
            click => actions::click(sp, m, click),
        }
    }
}

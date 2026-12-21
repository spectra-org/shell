//! The feature's loop: registers every plugin, starts the runners, applies
//! their reports, publishes `state.plugins`, sends the one notice when a
//! plugin stops, and carries out the clients' asks.

use std::collections::{HashMap, HashSet};
use std::future::Future;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::{SystemTime, UNIX_EPOCH};

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{
    CustomModule, Health, Mode, PluginKind, PluginOp, PluginStatus, PluginsInfo,
};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc::{self, UnboundedSender};

use crate::command::runner::{Control, Runner};
use crate::command::{actions, describe};
use crate::config::Plugins;
use crate::health::backoff::Backoff;
use crate::health::{Report, Reporter};
use crate::log::PluginLog;
use crate::ports::spawn::Spawner;
use crate::process;
use crate::registry::{Effect, Registry};

/// The tag of a plugin's notice: `plugin:<name>`.
pub const TAG: &str = "plugin:";

/// What the loop runs.
pub struct Setup {
    pub custom: Vec<CustomModule>,
    pub plugins: Plugins,
    /// The `custom:<name>` / `plugin:<name>` entries some bar lists.
    pub placed: HashSet<String>,
    pub spawner: Arc<dyn Spawner>,
    /// `$XDG_STATE_HOME/spectra/plugins`.
    pub log_dir: PathBuf,
}

/// Aborts the runners with the loop (a config reload drops it).
struct Tasks(Vec<JoinHandle<()>>);

impl Drop for Tasks {
    fn drop(&mut self) {
        for t in &self.0 {
            t.abort();
        }
    }
}

/// A running command module: its config, log and control.
pub struct Module {
    pub cfg: CustomModule,
    pub log: PluginLog,
    pub ctl: UnboundedSender<Control>,
}

fn now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_secs())
}

fn notice(name: &str, reason: &str) -> Event {
    Event::NoticeActions {
        summary: format!("Plugin {name} stopped"),
        body: format!("{reason}\nSettings › Plugins can start it again."),
        tag: format!("{TAG}{name}"),
        actions: vec![
            ("log".into(), "Open log".into()),
            ("settings".into(), "Settings".into()),
        ],
    }
}

pub fn run(bus: Bus, s: Setup) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let (tx, mut reports) = mpsc::unbounded_channel::<(String, Report)>();
        let mut reg = Registry::default();
        let mut modules: HashMap<String, Module> = HashMap::new();
        let mut tasks = Tasks(Vec::new());
        for m in s.custom {
            let placed = s.placed.contains(&format!("custom:{}", m.name));
            let log = PluginLog::open(&s.log_dir, &m.name);
            reg.add(PluginStatus {
                name: m.name.clone(),
                kind: PluginKind::Command,
                source: "config.toml [[bar.custom]]".into(),
                detail: describe(&m),
                slots: vec!["bar".into()],
                placed,
                health: if placed {
                    Health::Starting
                } else {
                    Health::Off
                },
                max_tries: Backoff::max_tries(),
                log: log.path().display().to_string(),
                ..Default::default()
            });
            if !placed {
                continue;
            }
            let (ctl, crx) = mpsc::unbounded_channel();
            let runner = Runner {
                module: m.clone(),
                spawner: s.spawner.clone(),
                log: log.clone(),
                report: Reporter::new(&m.name, tx.clone()),
            };
            tasks.0.push(spectra_core::rt::spawn(runner.run(crx)));
            modules.insert(m.name.clone(), Module { cfg: m, log, ctl });
        }
        let mut procs: HashMap<String, process::Handle> = HashMap::new();
        // Tier 3 takes the process plugins; tier 2 registers the rest.
        for (name, e) in &s.plugins {
            let cx = process::Ctx {
                spawner: &s.spawner,
                log_dir: &s.log_dir,
                reporter: Reporter::new(name, tx.clone()),
                placed: s.placed.contains(&format!("plugin:{name}")),
                sharing: false,
            };
            if let Some(started) = process::register(&mut reg, name, e, cx) {
                if let Some((h, t)) = started {
                    procs.insert(name.clone(), h);
                    tasks.0.push(t);
                }
                continue;
            }
            reg.add(PluginStatus {
                name: name.clone(),
                kind: PluginKind::Qml,
                source: e
                    .src
                    .clone()
                    .unwrap_or_else(|| format!("~/.config/spectra/plugins/{name}")),
                placed: s.placed.contains(&format!("plugin:{name}")),
                reason: "QML plugins are not loaded by this build yet".into(),
                ..Default::default()
            });
        }
        let mut last = PluginsInfo::default();
        // A share is on: the privacy hold or the sharing mode (as the shell sees it).
        let (mut hold, mut mode, mut sharing) = (false, false, false);
        loop {
            if (hold || mode) != sharing {
                sharing = hold || mode;
                for h in procs.values() {
                    let _ = h.ctl.send(process::runner::Control::Sharing(sharing));
                }
            }
            let info = reg.info();
            if info != last {
                bus.publish(Event::slice(info.clone()));
                last = info;
            }
            spectra_core::select! {
                Some((name, r)) = reports.recv() => {
                    match reg.apply(&name, r, now()) {
                        Some(Effect::Stopped { name, reason, .. }) => bus.publish(notice(&name, &reason)),
                        Some(Effect::Notify { name, summary, body }) => bus.publish(Event::Notice {
                            summary: format!("{name}: {summary}"),
                            body,
                        }),
                        None => {}
                    }
                }
                ev = rx.recv() => match ev {
                    Ok(Event::Client(ClientMsg::Plugin { op, name, row })) => {
                        match procs.get(&name) {
                            Some(h) if op != PluginOp::Log => process::op(h, &reg, op, &name, row),
                            _ => client(&s.spawner, &reg, &modules, &tx, op, &name, row),
                        }
                    }
                    Ok(Event::NoticeInvoked { tag, action }) => {
                        if let Some(name) = tag.strip_prefix(TAG) {
                            match action.as_str() {
                            "log" => client(&s.spawner, &reg, &modules, &tx, PluginOp::Log, name, None),
                            "settings" => bus.publish(Event::Client(ClientMsg::Settings {
                                page: Some("plugins".into()),
                            })),
                            _ => {}
                            }
                        }
                    }
                    Ok(Event::ShareHold(on)) => hold = on,
                    Ok(Event::ModesChanged(m)) => mode = m.contains(&Mode::Sharing),
                    Ok(Event::Flush) => {
                        for h in procs.values() {
                            let _ = h.ctl.send(process::runner::Control::Stop);
                        }
                    }
                    Ok(_) => {}
                    Err(RecvError::Lagged(n)) => eprintln!("plugins: bus lagged by {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
            }
        }
    }
}

fn client(
    spawner: &Arc<dyn Spawner>,
    reg: &Registry,
    modules: &HashMap<String, Module>,
    tx: &UnboundedSender<(String, Report)>,
    op: PluginOp,
    name: &str,
    row: Option<usize>,
) {
    if op == PluginOp::Log {
        let Some(p) = reg.get(name).filter(|p| !p.log.is_empty()) else {
            return;
        };
        if let Err(e) = spawner.detached(&["xdg-open".into(), p.log.clone()]) {
            eprintln!("plugins: can't open {}: {e}", p.log);
        }
        return;
    }
    let Some(m) = modules.get(name) else {
        eprintln!("plugins: {name:?} isn't a running command or process plugin");
        return;
    };
    let reporter = Reporter::new(name, tx.clone());
    match op {
        PluginOp::Restart => {
            let _ = m.ctl.send(Control::Restart);
        }
        PluginOp::Menu => actions::menu(spawner.clone(), m, reporter),
        PluginOp::Pick => {
            let exec = row.and_then(|r| reg.exec(name, r));
            match exec {
                Some(cmd) => actions::pick(spawner.clone(), m, reporter, cmd),
                None => eprintln!("plugins: {name}: no menu row {row:?}"),
            }
        }
        click => actions::click(spawner.clone(), m, click),
    }
}

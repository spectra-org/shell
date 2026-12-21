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
use crate::qml::{self, host::Host};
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
    /// `$XDG_CACHE_HOME/spectra/plugin-copies`: restarted QML plugins load from here.
    pub copies: PathBuf,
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

/// The `[plugins.<name>]` the loop runs: tier 2's host, tier 3's runners.
struct Tiers {
    host: Host,
    procs: HashMap<String, process::Handle>,
}

impl Tiers {
    /// Registers one `[plugins.<name>]`: tier 3 takes a process plugin and
    /// starts it, tier 2 reads and checks the rest.
    fn register(
        &mut self,
        reg: &mut Registry,
        tasks: &mut Tasks,
        s: &Setup,
        tx: &UnboundedSender<(String, Report)>,
        name: &str,
        sharing: bool,
    ) {
        let Some(e) = s.plugins.get(name) else {
            return;
        };
        let placed = s.placed.contains(&format!("plugin:{name}"));
        let cx = process::Ctx {
            spawner: &s.spawner,
            log_dir: &s.log_dir,
            reporter: Reporter::new(name, tx.clone()),
            placed,
            sharing,
        };
        if let Some(started) = process::register(reg, name, e, cx) {
            if let Some((h, t)) = started {
                self.procs.insert(name.to_string(), h);
                tasks.0.push(t);
            }
            return;
        }
        let r = qml::register(name, e, &s.placed, &s.log_dir);
        reg.add(r.status);
        if let Some(q) = r.qml {
            self.host.add(name, e.clone(), q, r.log);
        }
    }
}

pub fn run(bus: Bus, mut s: Setup) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let (tx, mut reports) = mpsc::unbounded_channel::<(String, Report)>();
        let mut reg = Registry::default();
        let mut modules: HashMap<String, Module> = HashMap::new();
        let mut tasks = Tasks(Vec::new());
        for m in std::mem::take(&mut s.custom) {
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
        let mut tiers = Tiers {
            host: Host::new(s.spawner.clone(), tx.clone(), s.copies.clone()),
            procs: HashMap::new(),
        };
        let names: Vec<String> = s.plugins.keys().cloned().collect();
        for name in &names {
            tiers.register(&mut reg, &mut tasks, &s, &tx, name, false);
        }
        let mut last = PluginsInfo::default();
        // A share is on: the privacy hold or the sharing mode (as the shell sees it).
        let (mut hold, mut mode, mut sharing) = (false, false, false);
        loop {
            if (hold || mode) != sharing {
                sharing = hold || mode;
                for h in tiers.procs.values() {
                    let _ = h.ctl.send(process::runner::Control::Sharing(sharing));
                }
            }
            let mut info = reg.info();
            info.qml = tiers.host.view();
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
                    Ok(Event::Client(ClientMsg::Plugin { op, name, slot, text, id, .. }))
                        if tiers.host.has(&name) && op != PluginOp::Log => {
                        tiers.host.op(op, &name, slot, text, id);
                    }
                    Ok(Event::PluginCall(c)) => tiers.host.call(c),
                    Ok(Event::Client(ClientMsg::Plugin { op, name, row, .. }))
                        if tiers.procs.contains_key(&name) && op != PluginOp::Log => {
                        process::op(&tiers.procs[&name], &reg, op, &name, row);
                    }
                    // A plugin that isn't running (failed its checks, gave up
                    // at start): read it again.
                    Ok(Event::Client(ClientMsg::Plugin { op: PluginOp::Restart, name, .. }))
                        if s.plugins.contains_key(&name) => {
                        tiers.register(&mut reg, &mut tasks, &s, &tx, &name, sharing);
                    }
                    Ok(Event::Client(ClientMsg::Plugin { op, name, row, .. })) => {
                        client(&s.spawner, &reg, &modules, &tx, op, &name, row);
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
                        for h in tiers.procs.values() {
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

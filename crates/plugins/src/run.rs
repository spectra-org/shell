//! The feature's loop: registers every plugin, starts the runners, applies
//! their reports, publishes `state.plugins`, sends the one notice when a
//! plugin stops, and carries out the clients' asks.

use std::collections::HashSet;
use std::future::Future;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::{SystemTime, UNIX_EPOCH};

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{CustomModule, Mode, PluginOp, PluginsInfo};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;

use crate::config::Plugins;
use crate::health::Report;
use crate::live::Live;
use crate::ports::spawn::Spawner;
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
    /// `$XDG_CACHE_HOME/spectra/plugin-copies`: restarted looks load from here.
    pub copies: PathBuf,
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

pub fn run(bus: Bus, mut s: Setup) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let (tx, mut reports) = mpsc::unbounded_channel::<(String, Report)>();
        let mut reg = Registry::default();
        let mut live = Live::new(s.spawner.clone(), tx, s.copies.clone(), s.log_dir.clone());
        for m in std::mem::take(&mut s.custom) {
            live.inline(&mut reg, m, &s.placed);
        }
        let names: Vec<String> = s.plugins.keys().cloned().collect();
        for name in &names {
            live.register(&mut reg, &s.plugins, &s.placed, name, false);
        }
        let mut last = PluginsInfo::default();
        // A share is on: the privacy hold or the sharing mode (as the shell sees it).
        let (mut hold, mut mode, mut sharing) = (false, false, false);
        loop {
            if (hold || mode) != sharing {
                sharing = hold || mode;
                live.sharing(sharing);
            }
            let mut info = reg.info();
            info.qml = live.host.view();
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
                    Ok(Event::Client(ClientMsg::Plugin { op, name, slot, text, id, row, .. })) => match op {
                        PluginOp::Log => open_log(&s.spawner, &reg, &name),
                        PluginOp::Restart => {
                            live.restart(&mut reg, &s.plugins, &s.placed, &name, sharing);
                        }
                        PluginOp::Send => live.send(&name, text),
                        PluginOp::Command => live.command(&mut reg, &name, text.as_deref().unwrap_or_default()),
                        PluginOp::Window => live.window(&name, text.as_deref() == Some("open")),
                        PluginOp::Loaded | PluginOp::Failed | PluginOp::Stop | PluginOp::LogLine
                        | PluginOp::Run | PluginOp::Stream => {
                            live.host.op(op, &name, slot, text, id);
                            if op == PluginOp::Failed {
                                live.look_failed(&mut reg, &name);
                            }
                        }
                        _ => live.act(&reg, op, &name, row),
                    },
                    Ok(Event::PluginCall(c)) => live.host.call(c),
                    Ok(Event::NoticeInvoked { tag, action }) => {
                        if let Some(name) = tag.strip_prefix(TAG) {
                            match action.as_str() {
                                "log" => open_log(&s.spawner, &reg, name),
                                "settings" => bus.publish(Event::Client(ClientMsg::Settings {
                                    page: Some("plugins".into()),
                                })),
                                _ => {}
                            }
                        }
                    }
                    Ok(Event::ShareHold(on)) => hold = on,
                    Ok(Event::ModesChanged(m)) => mode = m.contains(&Mode::Sharing),
                    Ok(Event::Flush) => live.stop_all(),
                    Ok(_) => {}
                    Err(RecvError::Lagged(n)) => eprintln!("plugins: bus lagged by {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
            }
        }
    }
}

/// Opens a plugin's log (xdg-open).
fn open_log(spawner: &Arc<dyn Spawner>, reg: &Registry, name: &str) {
    let Some(p) = reg.get(name).filter(|p| !p.log.is_empty()) else {
        return;
    };
    if let Err(e) = spawner.detached(&["xdg-open".into(), p.log.clone()]) {
        eprintln!("plugins: can't open {}: {e}", p.log);
    }
}

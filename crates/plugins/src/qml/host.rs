//! The loaded QML plugins at run time: what the shell loads, its load
//! reports as health, restarts, `log()` lines and the plugins' commands.

use std::collections::{BTreeMap, HashMap};
use std::path::{Path, PathBuf};
use std::sync::Arc;

use spectra_core::model::{Health, PluginCall, PluginOp, QmlPlugin};
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::mpsc::UnboundedSender;

use super::{calls, check};
use crate::config::PluginEntry;
use crate::health::Report;
use crate::log::PluginLog;
use crate::manifest::{Manifest, Problem};
use crate::ports::spawn::Spawner;

/// A `stream`s a plugin may keep open at once.
pub const MAX_STREAMS: usize = 16;
/// A `log()` line's longest length.
const MAX_LOG: usize = 1000;

struct Plugin {
    entry: PluginEntry,
    /// It has a program: that one's health is the plugin's while it loads.
    program: bool,
    view: QmlPlugin,
    log: PluginLog,
    /// Slots that failed and why, until a restart.
    failed: BTreeMap<String, String>,
    streams: HashMap<u64, JoinHandle<()>>,
    runs: Vec<JoinHandle<()>>,
}

impl Drop for Plugin {
    fn drop(&mut self) {
        for t in self.streams.values().chain(&self.runs) {
            t.abort();
        }
    }
}

pub struct Host {
    plugins: BTreeMap<String, Plugin>,
    /// Where a restarted plugin's fresh copies go (`copies::fresh`).
    copies: PathBuf,
    spawner: Arc<dyn Spawner>,
    tx: UnboundedSender<(String, Report)>,
}

impl Drop for Host {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.copies);
    }
}

impl Host {
    pub fn new(
        spawner: Arc<dyn Spawner>,
        tx: UnboundedSender<(String, Report)>,
        copies: PathBuf,
    ) -> Host {
        Host {
            plugins: BTreeMap::new(),
            copies,
            spawner,
            tx,
        }
    }

    pub fn add(
        &mut self,
        name: &str,
        entry: PluginEntry,
        view: QmlPlugin,
        log: PluginLog,
        program: bool,
    ) {
        self.plugins.insert(
            name.to_string(),
            Plugin {
                entry,
                program,
                view,
                log,
                failed: BTreeMap::new(),
                streams: HashMap::new(),
                runs: Vec::new(),
            },
        );
    }

    pub fn has(&self, name: &str) -> bool {
        self.plugins.contains_key(name)
    }

    /// `state.plugins.qml`.
    pub fn view(&self) -> BTreeMap<String, QmlPlugin> {
        self.plugins
            .iter()
            .map(|(n, p)| (n.clone(), p.view.clone()))
            .collect()
    }

    fn report(&self, name: &str, r: Report) {
        let _ = self.tx.send((name.to_string(), r));
    }

    /// A client's op on a QML plugin (`Log` is the loop's, as for every kind).
    pub fn op(
        &mut self,
        op: PluginOp,
        name: &str,
        slot: Option<String>,
        text: Option<String>,
        id: Option<u64>,
    ) {
        let Some(p) = self.plugins.get_mut(name) else {
            return;
        };
        let slot = slot.unwrap_or_else(|| "?".into());
        match op {
            PluginOp::Loaded => {
                p.log.line(&format!("loaded into {slot}"));
                if p.failed.is_empty() && !p.program {
                    self.report(name, Report::health(Health::Running, ""));
                }
            }
            PluginOp::Failed => {
                let why = text.unwrap_or_else(|| "failed".into());
                let why: String = why.chars().take(MAX_LOG).collect();
                p.log.line(&format!("failed in {slot}: {why}"));
                if p.failed.insert(slot.clone(), why.clone()).as_ref() == Some(&why) {
                    return;
                }
                let tail = p.log.tail();
                self.report(
                    name,
                    Report::Health {
                        health: Health::Stopped,
                        reason: format!("{slot}: {why}"),
                        tries: 0,
                        retry_s: None,
                        tail,
                    },
                );
            }
            PluginOp::Restart => self.restart(name),
            PluginOp::Stop => {
                if let Some(t) = id.and_then(|id| p.streams.remove(&id)) {
                    t.abort();
                }
            }
            PluginOp::LogLine => {
                let t: String = text.unwrap_or_default().chars().take(MAX_LOG).collect();
                p.log.line(&t);
            }
            _ => {}
        }
    }

    /// Reads the folder again (a changed plugin, a fixed import), and the
    /// shell loads it anew.
    fn restart(&mut self, name: &str) {
        let Some(p) = self.plugins.get_mut(name) else {
            return;
        };
        p.failed.clear();
        for (_, t) in p.streams.drain() {
            t.abort();
        }
        p.log.line("restart");
        let dir = Path::new(&p.view.dir).to_path_buf();
        let checked: Result<QmlPlugin, Problem> =
            Manifest::read(&dir, name).and_then(|m| check(&m, &dir, &p.entry, p.view.rev + 1));
        let r = match checked {
            Ok(mut v) => {
                if let Err(e) = super::copies::fresh(&mut v, name, &self.copies) {
                    p.log.line(&format!(
                        "no fresh copy ({e}): changed helper files may keep their old code"
                    ));
                }
                p.view = v;
                Report::health(Health::Starting, "")
            }
            Err(e) => {
                p.log.line(&format!("not loaded: {}", e.reason));
                p.view.rev += 1;
                p.view.slots.clear();
                Report::health(e.health, e.reason)
            }
        };
        self.report(name, r);
    }

    /// A `run` or `stream` of a loaded plugin; anything else is refused.
    pub fn call(&mut self, c: PluginCall) {
        let refuse = |c: &PluginCall, why: &str| {
            let _ = c.reply.0.send(spectra_core::protocol::ServerMsg::PluginOut(
                spectra_core::model::PluginOut {
                    name: c.name.clone(),
                    id: c.id,
                    lines: vec![],
                    done: true,
                    code: None,
                    error: Some(why.into()),
                },
            ));
        };
        let Some(p) = self.plugins.get_mut(&c.name) else {
            return refuse(&c, "not a loaded QML plugin");
        };
        p.runs.retain(|t| !t.is_finished());
        p.streams.retain(|_, t| !t.is_finished());
        let sp = self.spawner.clone();
        let log = p.log.clone();
        match c.op {
            PluginOp::Run => p.runs.push(spectra_core::rt::spawn(calls::run(sp, c, log))),
            PluginOp::Stream if p.streams.len() >= MAX_STREAMS => {
                refuse(&c, "too many streams open")
            }
            PluginOp::Stream => {
                let id = c.id;
                if let Some(old) = p
                    .streams
                    .insert(id, spectra_core::rt::spawn(calls::stream(sp, c, log)))
                {
                    old.abort();
                }
            }
            _ => refuse(&c, "not a call"),
        }
    }
}

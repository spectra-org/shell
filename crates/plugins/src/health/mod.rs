//! The health model every tier shares: what a plugin's runner reports to
//! the registry, and the backoff it restarts with.

pub mod backoff;

use spectra_core::model::{Health, MenuRow, ModuleView};
use spectra_core::rt::sync::mpsc::UnboundedSender;

/// One change a plugin's runner reports (any tier).
#[derive(Clone, Debug, PartialEq)]
pub enum Report {
    /// Its health changed. `reason`: why (stopped, backing off,
    /// incompatible); `tail`: the log's last lines on a failure.
    Health {
        health: Health,
        reason: String,
        tries: u32,
        retry_s: Option<u32>,
        tail: Vec<String>,
    },
    /// A warning while it keeps running (a bad line), `None` clears it.
    Warning(Option<String>),
    /// A command module's new value.
    Value(ModuleView),
    /// A command module's menu rows and their commands.
    Menu {
        rows: Vec<MenuRow>,
        execs: Vec<String>,
    },
    /// A running program's launcher commands (its `commands` message).
    Commands(Vec<spectra_core::model::PluginCommand>),
    /// A process plugin's `notify`, already rate limited by its runner.
    Notify { summary: String, body: String },
}

impl Report {
    pub fn health(health: Health, reason: impl Into<String>) -> Report {
        Report::Health {
            health,
            reason: reason.into(),
            tries: 0,
            retry_s: None,
            tail: Vec::new(),
        }
    }
}

/// A runner's handle to the registry: its reports, under its name.
#[derive(Clone)]
pub struct Reporter {
    name: String,
    tx: UnboundedSender<(String, Report)>,
}

impl Reporter {
    pub fn new(name: &str, tx: UnboundedSender<(String, Report)>) -> Reporter {
        Reporter {
            name: name.to_string(),
            tx,
        }
    }

    pub fn send(&self, r: Report) {
        let _ = self.tx.send((self.name.clone(), r));
    }

    pub fn name(&self) -> &str {
        &self.name
    }
}

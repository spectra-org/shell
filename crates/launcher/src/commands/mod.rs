//! The launcher's commands mode: which rows exist (registry), the
//! power rows (power), what the daemon runs (argv) and how (runner).

pub mod power;
pub mod registry;
pub mod runner;
#[cfg(test)]
mod tests;

use crate::config::Config;
use power::{PowerAction, PowerAvail};

/// The features that bring their own rows; the daemon fills it from its
/// config. Off: the rows are left out. No row opens an app that has its
/// own launcher entry (music, calendar, home).
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Features {
    pub notifications: bool,
    pub screenshot: bool,
    pub record: bool,
    pub fingerprint: bool,
}

/// What the daemon runs for `id`; None: not a `run` row (the shell's, or
/// unknown, or not available).
pub fn argv(cfg: &Config, avail: PowerAvail, id: &str) -> Option<Vec<String>> {
    if let Some(a) = PowerAction::from_id(id) {
        if !cfg.power.actions.contains(&a) || !a.available(avail) {
            return None;
        }
        return cfg
            .power
            .commands
            .get(&a)
            .cloned()
            .or_else(|| a.default_command());
    }
    let i: usize = id.strip_prefix("custom.")?.parse().ok()?;
    cfg.commands.get(i).map(|c| c.command.clone())
}

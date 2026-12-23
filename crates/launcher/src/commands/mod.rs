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
            .or_else(|| a.default_command())
            .map(home_words_env);
    }
    let i: usize = id.strip_prefix("custom.")?.parse().ok()?;
    cfg.commands
        .get(i)
        .map(|c| home_words_env(c.command.clone()))
}

/// `argv` with a leading `~` or `~/` of a word as the home, as a shell
/// would expand it (the daemon runs argv without one). `~user` stays.
pub fn home_words(argv: Vec<String>, home: Option<&str>) -> Vec<String> {
    let Some(h) = home.filter(|h| !h.is_empty()) else {
        return argv;
    };
    argv.into_iter()
        .map(|w| match w.strip_prefix('~') {
            Some(rest) if rest.is_empty() || rest.starts_with('/') => format!("{h}{rest}"),
            _ => w,
        })
        .collect()
}

pub(crate) fn home_words_env(argv: Vec<String>) -> Vec<String> {
    home_words(argv, std::env::var("HOME").ok().as_deref())
}

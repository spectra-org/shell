//! What a feature gives the daemon: its tasks, built from its own config.
//! The daemon keeps one list of features and starts them in order; it knows
//! nothing else about them.

use std::future::Future;
use std::path::{Path, PathBuf};
use std::pin::Pin;

use crate::bus::Bus;
use crate::slice::Slice;

/// A module task: runs until the daemon drops it; an error stops the daemon.
pub type Task = Pin<Box<dyn Future<Output = anyhow::Result<()>> + Send>>;

/// A feature with its config, ready to start.
pub trait Feature {
    /// Its name, as in the config (`bar`, `lock` …).
    fn name(&self) -> &'static str;

    /// Its tasks. Each must subscribe to `ctx.bus` here, synchronously: the
    /// daemon starts the first task only after every feature has started.
    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>>;

    /// The defaults of its parts of `state` (`crate::slice`), so every part
    /// is there from the first state on.
    fn defaults(&self) -> Vec<Slice> {
        Vec::new()
    }

    /// Its trigger, condition and action kinds and its settings (127).
    fn reactions(&self) -> crate::reactions::Registry {
        crate::reactions::Registry::default()
    }
}

/// What every feature gets.
pub struct Ctx {
    pub bus: Bus,
    pub dirs: Dirs,
    /// The daemon's start, not a config reload.
    pub first: bool,
}

/// The daemon's directories, each already `…/spectra`.
#[derive(Clone, Debug, Default)]
pub struct Dirs {
    state: Option<PathBuf>,
    cache: Option<PathBuf>,
    config: Option<PathBuf>,
}

impl Dirs {
    /// `$XDG_STATE_HOME`, `$XDG_CACHE_HOME`, `$XDG_CONFIG_HOME`, each with
    /// its `$HOME` fallback.
    pub fn from_env() -> Self {
        let var = |k: &str| std::env::var_os(k).filter(|v| !v.is_empty());
        let home = std::env::var_os("HOME").map(PathBuf::from);
        let base = |xdg: &str, rel: &str| {
            var(xdg)
                .map(PathBuf::from)
                .or_else(|| home.as_ref().map(|h| h.join(rel)))
                .map(|b| b.join("spectra"))
        };
        Dirs {
            state: base("XDG_STATE_HOME", ".local/state"),
            cache: base("XDG_CACHE_HOME", ".cache"),
            config: base("XDG_CONFIG_HOME", ".config"),
        }
    }

    /// All three under `root` (tests).
    pub fn under(root: &Path) -> Self {
        Dirs {
            state: Some(root.join("state/spectra")),
            cache: Some(root.join("cache/spectra")),
            config: Some(root.join("config/spectra")),
        }
    }

    /// `<state>/spectra/<file>`.
    pub fn state(&self, file: &str) -> anyhow::Result<PathBuf> {
        self.state
            .as_ref()
            .map(|d| d.join(file))
            .ok_or_else(|| anyhow::anyhow!("HOME is unset; set XDG_STATE_HOME"))
    }

    /// `<cache>/spectra/<name>`.
    pub fn cache(&self, name: &str) -> anyhow::Result<PathBuf> {
        self.cache
            .as_ref()
            .map(|d| d.join(name))
            .ok_or_else(|| anyhow::anyhow!("HOME is unset; set XDG_CACHE_HOME"))
    }

    /// `<config>/spectra/<name>`.
    pub fn config(&self, name: &str) -> Option<PathBuf> {
        self.config.as_ref().map(|d| d.join(name))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dirs_join_under_spectra() {
        let d = Dirs::under(Path::new("/r"));
        assert_eq!(
            d.state("x.json").unwrap(),
            Path::new("/r/state/spectra/x.json")
        );
        assert_eq!(d.cache("t").unwrap(), Path::new("/r/cache/spectra/t"));
        assert_eq!(d.config("s"), Some(PathBuf::from("/r/config/spectra/s")));
    }

    #[test]
    fn no_home_is_an_error_for_state() {
        let d = Dirs::default();
        let e = d.state("x").unwrap_err().to_string();
        assert!(e.contains("XDG_STATE_HOME"), "{e}");
        assert!(d.cache("x").is_err());
        assert_eq!(d.config("x"), None);
    }
}

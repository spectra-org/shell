//! Brightness module: external monitors via ddcutil (DDC/CI), laptop
//! panels via brightnessctl. Publishes `BrightnessChanged` and handles
//! `BrightnessSet`. The event loop never awaits a command: detection runs
//! in a spawned task, writes in one worker per monitor that keeps only the
//! latest pending value.

pub mod feature;
pub use feature::BrightnessFeature;

pub mod backlight;
pub mod detect;
mod dim;
mod kbd;
mod keys;
pub mod node;
mod write;

pub use write::Backend;
pub(crate) use write::{Abort, Writer, spawn_writer};

pub use backlight::Io;
pub use keys::Keys;

use std::collections::{BTreeMap, BTreeSet};
use std::future::Future;
use std::io;
use std::sync::Arc;
use std::time::Duration;

use anyhow::{anyhow, bail};
use serde::Deserialize;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{BrightnessChange, BrightnessMap, Monitor, Roles};
pub use spectra_core::rt::BoxFuture;
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;

/// Runs an argv (never a shell) and returns its stdout.
pub type Runner = Arc<dyn Fn(Vec<String>) -> BoxFuture<'static, io::Result<String>> + Send + Sync>;

/// The real runner: tokio `Command`, killed when the future is dropped (a
/// timeout), non-zero exit → error with stderr.
pub fn system_runner() -> Runner {
    Arc::new(|argv: Vec<String>| {
        Box::pin(async move {
            let (prog, args) = argv
                .split_first()
                .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "empty argv"))?;
            let out = spectra_core::rt::process::Command::new(prog)
                .args(args)
                .stdin(std::process::Stdio::null())
                .kill_on_drop(true)
                .output()
                .await?;
            if !out.status.success() {
                let err = String::from_utf8_lossy(if out.stderr.is_empty() {
                    &out.stdout
                } else {
                    &out.stderr
                });
                return Err(io::Error::other(format!(
                    "{prog} exited with {}: {}",
                    out.status,
                    err.trim()
                )));
            }
            Ok(String::from_utf8_lossy(&out.stdout).into_owned())
        })
    })
}

/// `[brightness]`: monitor brightness via ddcutil (external) and
/// brightnessctl (built-in).
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Off: no monitor is detected or controlled.
    pub enable: bool,
    /// Percent per brightness up/down step, 1-50.
    #[schemars(range(min = 1, max = 50))]
    pub step_percent: u32,
    /// Monitor specs (role, port or `desc:`) never controlled.
    pub ignore: Vec<String>,
    /// Which screens the brightness keys change: `"focused"` (the monitor
    /// the pointer is on), `"all"` or `"panel"` (the laptop's own; the
    /// focused one without a panel).
    pub keys: Keys,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            enable: true,
            step_percent: 5,
            ignore: Vec::new(),
            keys: Keys::Focused,
        }
    }
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        self.validate_inner()
            .map_err(|e| anyhow!("brightness: {e}"))
    }

    fn validate_inner(&self) -> anyhow::Result<()> {
        if !(1..=50).contains(&self.step_percent) {
            bail!("step_percent must be 1-50, got {}", self.step_percent);
        }
        for s in &self.ignore {
            if s.is_empty() || s == "desc:" {
                bail!("ignore: {s:?} is not a monitor spec");
            }
        }
        Ok(())
    }
}

/// Does `spec` (role, port or `desc:`) select the monitor `name`?
fn applies(spec: &str, name: &str, monitors: &[Monitor], roles: &Roles) -> bool {
    match roles.slot(spec) {
        Some(slot) => slot == Some(name),
        None => match monitors.iter().find(|m| m.name == name) {
            Some(m) => m.matches(spec),
            None => name == spec,
        },
    }
}

/// Hyprland's monitors minus the ignored ones, in Hyprland order. Empty
/// while a role in `ignore` can't be resolved yet, so an ignored monitor
/// never shows up.
fn allowed(cfg: &Config, monitors: &[Monitor], roles: &Option<Roles>) -> Vec<String> {
    let empty = Roles::default();
    let r = match roles {
        Some(r) => r,
        None if cfg.ignore.iter().any(|s| empty.slot(s).is_some()) => return Vec::new(),
        None => &empty,
    };
    monitors
        .iter()
        .filter(|m| !cfg.ignore.iter().any(|s| applies(s, &m.name, monitors, r)))
        .map(|m| m.name.clone())
        .collect()
}

/// Delay before the one retry after a detection that missed an external
/// monitor: a freshly plugged monitor often isn't DDC-ready yet.
const RETRY_DELAY: Duration = Duration::from_millis(2500);

/// A detection result: generation, whether it was the retry, what it found.
type Detected = (u64, bool, detect::Found);

struct State {
    bus: Bus,
    cfg: Config,
    io: Io,
    monitors: Vec<Monitor>,
    roles: Option<Roles>,
    allowed: Vec<String>,
    /// Bumped per change of `allowed`; a result from an older one is dropped.
    generation: u64,
    detecting: Option<JoinHandle<()>>,
    found_tx: mpsc::UnboundedSender<Detected>,
    backends: BTreeMap<String, Backend>,
    values: BrightnessMap,
    writers: BTreeMap<String, Writer>,
    /// Monitors set while a detection ran: its (older) read loses.
    set_since_detect: BTreeSet<String>,
    /// Generation for which "no controllable monitor" was logged (key repeat).
    no_target_logged: Option<u64>,
    ddcutil_logged: bool,
    brightnessctl_logged: bool,
    /// The idle dim holds the panels down (`Some(None)`), or let go until
    /// then: their sysfs changes are its own.
    dimmed: Option<Option<spectra_core::rt::time::Instant>>,
    /// Watches the panel's backlight in sysfs; sends its name on a change.
    panel_watch: Option<Abort>,
    light_tx: mpsc::UnboundedSender<String>,
    kbd: kbd::Kbd,
}

impl State {
    fn publish(&self) {
        self.bus.publish(Event::slice(self.values.clone()));
    }

    fn publish_if(&self, before: &BrightnessMap) {
        if *before != self.values {
            self.publish();
        }
    }

    fn update_allowed(&mut self) {
        let next = allowed(&self.cfg, &self.monitors, &self.roles);
        let mut old: Vec<&String> = self.allowed.iter().collect();
        let mut new: Vec<&String> = next.iter().collect();
        old.sort();
        new.sort();
        if old == new {
            self.allowed = next;
            return;
        }
        self.allowed = next;
        // Drop vanished or ignored monitors at once; detection adds back.
        let before = self.values.clone();
        let keep = |n: &String| self.allowed.contains(n);
        self.values.retain(|n, _| keep(n));
        self.backends.retain(|n, _| keep(n));
        self.writers.retain(|n, _| keep(n));
        self.publish_if(&before);
        self.generation += 1;
        if let Some(h) = self.detecting.take() {
            h.abort();
        }
        if self.allowed.is_empty() {
            return;
        }
        self.set_since_detect.clear();
        self.spawn_detect(false);
    }

    /// Starts a detection for the current generation; the retry waits
    /// `RETRY_DELAY` first.
    fn spawn_detect(&mut self, retry: bool) {
        let (generation, io, allowed, tx) = (
            self.generation,
            self.io.clone(),
            self.allowed.clone(),
            self.found_tx.clone(),
        );
        self.detecting = Some(spectra_core::rt::spawn(async move {
            if retry {
                spectra_core::rt::time::sleep(RETRY_DELAY).await;
            }
            let found = detect::detect(io.runner, allowed, io.sysfs.as_deref()).await;
            let _ = tx.send((generation, retry, found));
        }));
    }

    fn apply_found(&mut self, generation: u64, retry: bool, found: detect::Found) {
        if generation != self.generation {
            return;
        }
        self.detecting = None;
        if found.ddcutil_missing && !self.ddcutil_logged {
            self.ddcutil_logged = true;
            eprintln!("brightness: ddcutil not found; no DDC brightness");
        }
        if found.brightnessctl_missing && !self.brightnessctl_logged {
            self.brightnessctl_logged = true;
            eprintln!("brightness: brightnessctl not found; no backlight brightness");
        }
        let before = std::mem::take(&mut self.values);
        let mut old_backends = std::mem::take(&mut self.backends);
        let mut old_writers = std::mem::take(&mut self.writers);
        let mut read = BTreeSet::new();
        for (name, backend, pct) in found.monitors {
            let optimistic = before
                .get(&name)
                .filter(|_| self.set_since_detect.contains(&name))
                .copied();
            let writer = match old_writers.remove(&name) {
                Some(w) if old_backends.get(&name) == Some(&backend) => w,
                _ => {
                    let w = spawn_writer(name.clone(), backend.clone(), &self.io);
                    // A value set during detection still reaches the monitor.
                    if let Some(v) = optimistic {
                        w.tx.send_replace(v);
                    }
                    w
                }
            };
            self.values.insert(name.clone(), optimistic.unwrap_or(pct));
            self.writers.insert(name.clone(), writer);
            self.backends.insert(name.clone(), backend);
            read.insert(name);
        }
        // Still reported on the same bus but the read failed: keep the
        // previous entry rather than dropping a working monitor.
        for (name, bus) in found.unread {
            let same_bus =
                matches!(old_backends.get(&name), Some(Backend::Ddc { bus: b, .. }) if *b == bus);
            if let (true, Some(v), Some(w), Some(b)) = (
                same_bus,
                before.get(&name),
                old_writers.remove(&name),
                old_backends.remove(&name),
            ) {
                self.values.insert(name.clone(), *v);
                self.writers.insert(name.clone(), w);
                self.backends.insert(name, b);
            }
        }
        // Writers left in `old_writers` are dropped here, which aborts them.
        drop(old_writers);
        self.publish_if(&before);
        self.watch_panel();
        // One delayed retry when an external monitor wasn't found or read.
        let missed = self
            .allowed
            .iter()
            .any(|n| !detect::is_panel(n) && !read.contains(n));
        if !retry && !found.ddcutil_missing && missed {
            self.spawn_detect(true);
        }
    }

    fn set(&mut self, monitor: Option<String>, change: BrightnessChange) {
        let targets: Vec<String> = match &monitor {
            None => self.values.keys().cloned().collect(),
            Some(spec) => {
                let roles = self.roles.clone().unwrap_or_default();
                self.values
                    .keys()
                    .filter(|n| applies(spec, n, &self.monitors, &roles))
                    .cloned()
                    .collect()
            }
        };
        if let (Some(spec), true) = (&monitor, targets.is_empty()) {
            eprintln!("brightness: {spec:?} matches no controllable monitor; request dropped");
            return;
        }
        if targets.is_empty() {
            if self.no_target_logged != Some(self.generation) {
                self.no_target_logged = Some(self.generation);
                eprintln!("brightness: no controllable monitor; request dropped");
            }
            return;
        }
        let before = self.values.clone();
        for name in targets {
            let cur = i64::from(self.values[&name]);
            let next = match change {
                BrightnessChange::Value(v) => i64::from(v),
                BrightnessChange::Step(s) => cur + i64::from(s) * i64::from(self.cfg.step_percent),
            }
            .clamp(0, 100) as u8;
            self.values.insert(name.clone(), next);
            self.set_since_detect.insert(name.clone());
            if let Some(w) = self.writers.get(&name) {
                w.tx.send_replace(next);
            }
        }
        self.publish_if(&before);
    }
}

/// The module on commands only (no sysfs, no logind): the tests.
pub fn run(bus: Bus, cfg: Config, runner: Runner) -> impl Future<Output = anyhow::Result<()>> {
    run_with(bus, cfg, Io::commands(runner))
}

pub fn run_with(bus: Bus, cfg: Config, io: Io) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        bus.publish(Event::slice(BrightnessMap::new()));
        bus.publish(Event::slice(spectra_core::model::KbdBacklight::default()));
        if !cfg.enable {
            loop {
                match rx.recv().await {
                    Err(RecvError::Closed) => return Ok(()),
                    _ => continue,
                }
            }
        }
        let (found_tx, mut found_rx) = mpsc::unbounded_channel();
        let (light_tx, mut light_rx) = mpsc::unbounded_channel();
        let kbd = kbd::Kbd::open(&io, light_tx.clone());
        let mut s = State {
            bus,
            cfg,
            io,
            monitors: Vec::new(),
            roles: None,
            allowed: Vec::new(),
            generation: 0,
            no_target_logged: None,
            detecting: None,
            found_tx,
            backends: BTreeMap::new(),
            values: BrightnessMap::new(),
            writers: BTreeMap::new(),
            set_since_detect: BTreeSet::new(),
            ddcutil_logged: false,
            brightnessctl_logged: false,
            dimmed: None,
            panel_watch: None,
            light_tx,
            kbd,
        };
        s.kbd.publish(&s.bus);
        loop {
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::WindowsChanged(snap)) => {
                        s.monitors = snap.monitors;
                        s.update_allowed();
                    }
                    Ok(Event::RolesChanged(r)) => {
                        s.roles = Some(r);
                        s.update_allowed();
                    }
                    Ok(Event::BrightnessSet { monitor, change }) => s.set(monitor, change),
                    Ok(Event::Dim(p)) => s.dim(p),
                    Ok(Event::BrightnessKey { focused, step }) => s.key(focused, step),
                    Ok(Event::KbdBrightnessSet(change)) => s.kbd_set(change),
                    Ok(_) => {}
                    Err(RecvError::Lagged(n)) => eprintln!("brightness: bus lagged, skipped {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
                Some((generation, retry, found)) = found_rx.recv() => s.apply_found(generation, retry, found),
                Some(name) = light_rx.recv() => s.light_changed(&name),
            }
        }
    }
}

#[cfg(test)]
mod tests;

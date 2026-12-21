//! The display service: tries a layout live and keeps or reverts it,
//! applies a set's profile when the set appears, rescues workspaces, and
//! answers the page. Talks to the compositor only through the
//! `DisplayBackend` port and persists through `LayoutStore`.

use std::sync::Arc;

use spectra_core::displays::{DisplayBackend, WorkspaceScheme};
use spectra_core::model::{
    DisplaysInfo, MainFrom, Output, OutputSetting, Snapped, Snapshot, is_panel,
};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::time::Instant;

use super::Config;
use super::arrange::{self, snap_scale, validate};
use super::profiles::{self, LayoutStore, Store, differs, identity, set_key};
use super::rescue::{Now, Rescue, stand_in};

/// A layout being tried: what to go back to.
pub(super) struct Try {
    pub before: Vec<OutputSetting>,
    /// What was asked for (before the lid's rule): what Keep saves.
    pub after: Vec<OutputSetting>,
    pub deadline: Instant,
    pub seq: u64,
}

pub struct Displays {
    pub(super) cfg: Config,
    pub(super) backend: Arc<dyn DisplayBackend>,
    store: Box<dyn LayoutStore>,
    pub(super) data: Store,
    pub(super) outputs: Vec<Output>,
    pub(super) set: Option<String>,
    rescue: Rescue,
    /// How workspaces are numbered, asked when the monitors change.
    scheme: WorkspaceScheme,
    pub(super) trying: Option<Try>,
    seq: u64,
    lid_closed: bool,
    pub(super) identify_seq: u64,
    pub(super) loaded: Option<bool>,
    pub(super) new_set: bool,
    pub(super) error: Option<String>,
    pub(super) snapped: Option<Snapped>,
    pub(super) main: Option<String>,
    pub(super) main_from: MainFrom,
    seen_monitors: Option<Vec<(String, i32, i32, i32)>>,
    last: Option<DisplaysInfo>,
}

impl Displays {
    pub fn new(cfg: Config, backend: Arc<dyn DisplayBackend>, store: Box<dyn LayoutStore>) -> Self {
        let data = store.load();
        Displays {
            rescue: Rescue::new(data.homes.clone(), data.away.clone()),
            scheme: WorkspaceScheme::Global,
            cfg,
            backend,
            store,
            data,
            outputs: Vec::new(),
            set: None,
            trying: None,
            seq: 0,
            lid_closed: false,
            identify_seq: 0,
            loaded: None,
            new_set: false,
            error: None,
            snapped: None,
            main: None,
            main_from: MainFrom::Largest,
            seen_monitors: None,
            last: None,
        }
    }

    /// When the try runs out.
    pub fn deadline(&self) -> Option<Instant> {
        self.trying.as_ref().map(|t| t.deadline)
    }

    /// The main monitor picked on the page for this set (an identity).
    pub fn main_override(&self) -> Option<String> {
        let p = self.data.profiles.get(self.set.as_deref()?)?;
        let key = p.main.clone()?;
        self.outputs
            .iter()
            .any(|o| identity(o, &self.outputs) == key)
            .then_some(key)
    }

    pub fn lid(&mut self, closed: bool) {
        self.lid_closed = closed;
    }

    /// A window snapshot: the outputs again when the monitors changed, then
    /// the rescue. `main`: the main monitor's connector; `held`: the dock
    /// layouts restore this set.
    pub async fn snapshot(
        &mut self,
        snap: &Snapshot,
        main: Option<String>,
        from: MainFrom,
        held: bool,
    ) {
        let mons: Vec<_> = snap
            .monitors
            .iter()
            .map(|m| (m.name.clone(), m.x, m.width, m.height))
            .collect();
        if self.seen_monitors.as_ref() != Some(&mons) {
            self.seen_monitors = Some(mons);
            self.refresh().await;
        }
        self.main = main;
        self.main_from = from;
        let now = Now {
            snap,
            main: self.main.as_deref(),
            scheme: &self.scheme,
            hold: held,
        };
        let step = self.rescue.observe(self.cfg.rescue, &now);
        if !step.moves.is_empty() {
            for m in &step.moves {
                eprintln!("displays: workspace {} to {}", m.workspace, m.monitor);
            }
            if let Err(e) = self.backend.move_workspaces(step.moves).await {
                eprintln!("displays: rescue: {e:#}");
            }
        }
        if !step.windows.is_empty() {
            for m in &step.windows {
                let class = snap.windows.iter().find(|w| w.address == m.address);
                let class = class.map_or("?", |w| w.class.as_str());
                eprintln!(
                    "displays: window {} ({class}) to workspace {} on {}",
                    m.address, m.workspace, m.monitor
                );
            }
            if let Err(e) = self.backend.move_windows(step.windows).await {
                eprintln!("displays: rescue: {e:#}");
            }
        }
        if step.dirty {
            self.data.homes = self.rescue.workspaces.homes.clone();
            self.data.away = self.rescue.windows.away.clone();
            self.store.save(&self.data);
        }
    }

    /// Reads the outputs; a new set gets its profile (or the notice).
    pub async fn refresh(&mut self) {
        let outs = match self.backend.outputs().await {
            Ok(o) => o,
            Err(e) => {
                eprintln!("displays: {e:#}");
                return;
            }
        };
        let key = set_key(&outs);
        let first = self.set.is_none();
        self.outputs = outs;
        if self.set.as_deref() != Some(key.as_str()) {
            self.set = Some(key.clone());
            if self.trying.take().is_some() {
                eprintln!("displays: the monitors changed during a try; it ends");
            }
            match self.data.profiles.get(&key).cloned() {
                Some(p) => {
                    self.new_set = false;
                    let want = profiles::settings(&p, &self.outputs);
                    if let (true, Some(want)) = (self.cfg.enable && self.cfg.profiles, want) {
                        let run = self.lid_rule(want.clone());
                        if differs(&self.outputs, &run) {
                            eprintln!("displays: applying the saved layout of {}", p.name);
                            self.run(run).await;
                            self.keep_file(want).await;
                        }
                    }
                }
                None => {
                    // One monitor alone has nothing to arrange.
                    self.new_set = self.cfg.enable
                        && self.outputs.len() > 1
                        && (!first || !self.data.profiles.is_empty());
                }
            }
        }
        if self.cfg.rescue.needs_scheme() {
            self.scheme = self.backend.workspace_scheme().await;
        }
        self.loaded = self.backend.kept_loaded().await;
    }

    /// The lid wins: closed with another monitor on, panels stay off.
    fn lid_rule(&self, mut s: Vec<OutputSetting>) -> Vec<OutputSetting> {
        let other_on = s
            .iter()
            .any(|x| x.enabled && !is_panel(&x.output) && !stand_in(&x.output));
        if self.lid_closed && other_on {
            for x in s.iter_mut().filter(|x| is_panel(&x.output)) {
                x.enabled = false;
            }
        }
        s
    }

    fn now(&self) -> Vec<OutputSetting> {
        self.outputs.iter().map(|o| o.now.clone()).collect()
    }

    async fn run(&mut self, s: Vec<OutputSetting>) {
        match self.backend.apply(s).await {
            Ok(()) => self.error = None,
            Err(e) => self.error = Some(format!("{e:#}")),
        }
        match self.backend.outputs().await {
            Ok(o) => self.outputs = o,
            Err(e) => eprintln!("displays: {e:#}"),
        }
    }

    async fn keep_file(&mut self, s: Vec<OutputSetting>) {
        if let Err(e) = self.backend.keep(s, self.outputs.clone()).await {
            self.error = Some(format!("{e:#}"));
        }
    }

    /// Tries a layout: checked, scales snapped, every output named.
    pub async fn try_layout(&mut self, mut s: Vec<OutputSetting>) {
        if !self.cfg.enable {
            self.error = Some("[displays] enable is off".into());
            return;
        }
        for x in &mut s {
            x.scale = snap_scale(&x.mode, x.scale);
            x.transform %= 4;
        }
        for o in &self.outputs {
            if !s.iter().any(|x| x.output == o.now.output) {
                s.push(o.now.clone());
            }
        }
        if let Err(p) = validate(&s, &self.outputs) {
            self.error = Some(p.to_string());
            return;
        }
        let before = match self.trying.take() {
            Some(t) => t.before,
            None => self.now(),
        };
        self.run(self.lid_rule(s.clone())).await;
        self.seq += 1;
        self.trying = Some(Try {
            before,
            after: s,
            deadline: Instant::now() + self.cfg.confirm(),
            seq: self.seq,
        });
    }

    /// Keeps the try (or the running layout) as this set's profile and in
    /// the compositor's file.
    pub async fn keep(&mut self) {
        let s = match self.trying.take() {
            Some(t) => t.after,
            None => self.now(),
        };
        let Some(key) = self.set.clone() else { return };
        let main = self.data.profiles.get(&key).and_then(|p| p.main.clone());
        self.data
            .profiles
            .insert(key, profiles::profile(&self.outputs, &s, main));
        self.store.save(&self.data);
        self.new_set = false;
        self.keep_file(s).await;
    }

    /// Back to the layout from before the try.
    pub async fn revert(&mut self) {
        if let Some(t) = self.trying.take() {
            self.run(t.before).await;
        }
    }

    /// The try ran out.
    pub async fn expire(&mut self) {
        if self.deadline().is_some_and(|d| Instant::now() >= d) {
            eprintln!("displays: no answer; going back");
            self.revert().await;
        }
    }

    fn main_or_first(&self) -> Option<String> {
        self.main
            .clone()
            .or_else(|| self.outputs.first().map(|o| o.now.output.clone()))
    }

    /// A message from a client; whether it was the display service's.
    pub async fn client(&mut self, msg: &ClientMsg) -> bool {
        match msg {
            ClientMsg::DisplaysApply { outputs } => self.try_layout(outputs.clone()).await,
            ClientMsg::DisplaysPreset { preset, output } => {
                let s = match (preset.as_str(), output) {
                    ("extend", _) => arrange::extend(&self.outputs),
                    ("mirror", _) => match self.main_or_first() {
                        Some(m) => arrange::mirror(&self.outputs, &m),
                        None => return true,
                    },
                    ("only", Some(o)) => arrange::only(&self.outputs, o),
                    _ => {
                        self.error = Some(format!("no preset {preset:?}"));
                        return true;
                    }
                };
                self.try_layout(s).await;
            }
            ClientMsg::DisplaysKeep => self.keep().await,
            ClientMsg::DisplaysRevert => self.revert().await,
            ClientMsg::DisplaysIdentify => self.identify_seq += 1,
            ClientMsg::DisplaysMain { output } => self.set_main(output.as_deref()),
            ClientMsg::DisplaysForget { profile } => {
                if profiles::forget(&mut self.data, profile) {
                    self.store.save(&self.data);
                } else {
                    eprintln!("displays: no profile {profile:?}");
                }
            }
            ClientMsg::DisplaysSnap {
                seq,
                outputs,
                moved,
            } => {
                let mut s = outputs.clone();
                arrange::snap(&mut s, moved);
                self.snapped = Some(Snapped {
                    seq: *seq,
                    outputs: s,
                });
            }
            _ => return false,
        }
        true
    }

    /// The main monitor for this set (a connector), or back to config.
    fn set_main(&mut self, output: Option<&str>) {
        let Some(key) = self.set.clone() else { return };
        let id = match output {
            Some(conn) => match self.outputs.iter().find(|o| o.now.output == conn) {
                Some(o) => Some(identity(o, &self.outputs)),
                None => {
                    self.error = Some(format!("{conn} is not connected"));
                    return;
                }
            },
            None => None,
        };
        let now = self.now();
        let p = self
            .data
            .profiles
            .entry(key)
            .or_insert_with(|| profiles::profile(&self.outputs, &now, None));
        p.main = id;
        self.store.save(&self.data);
    }

    /// The `displays` part when it changed.
    pub fn info(&mut self) -> Option<DisplaysInfo> {
        let info = super::info::build(self);
        (self.last.as_ref() != Some(&info)).then(|| {
            self.last = Some(info.clone());
            info
        })
    }
}

#[cfg(test)]
#[path = "service_tests.rs"]
mod tests;

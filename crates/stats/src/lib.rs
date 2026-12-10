pub mod feature;
pub use feature::StatsFeature;

pub mod fps;
mod gpu;
mod history;
pub mod pace;
pub mod place;
pub mod read;

use serde::Deserialize;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Fps, GameSession, Monitor, Roles, Stats, StatsHistory};
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::time::{Instant, Interval, MissedTickBehavior};
use std::path::PathBuf;

use pace::Pace;

/// MangoHud's `output_folder`: `$XDG_STATE_HOME/spectra/mangohud`
/// (home is shared with Steam's container, so Proton games reach it).
pub fn mangohud_dir() -> Option<PathBuf> {
    let state = std::env::var_os("XDG_STATE_HOME")
        .filter(|s| !s.is_empty())
        .map(PathBuf::from)
        .or_else(|| {
            std::env::var_os("HOME")
                .filter(|h| !h.is_empty())
                .map(|h| PathBuf::from(h).join(".local/state"))
        })?;
    Some(state.join("spectra/mangohud"))
}

/// `[stats]`: the stats panel shown while gaming.
#[derive(Deserialize, Default, schemars::JsonSchema)]
#[serde(default)]
pub struct Config {
    /// Which monitor shows the stats panel: a role (`comms`, `leftmost`, ...),
    /// `desc:`, `make:`, `model:`, `serial:` or a connector name. Never the
    /// main monitor or the game's; without a match the panel goes to the
    /// `comms` monitor, else the nearest other one (none: no panel).
    pub monitor: Option<String>,
    /// Overrides which DRM card to read GPU load from (e.g. `card1`).
    /// Default: the card with the most VRAM.
    pub gpu: Option<String>,
}

/// Where the readers look; injectable for tests.
#[derive(Clone)]
pub struct Paths {
    pub proc_stat: PathBuf,
    pub meminfo: PathBuf,
    pub drm_root: PathBuf,
    /// MangoHud's log directory; `None`: no FPS.
    pub mangohud: Option<PathBuf>,
}

impl Default for Paths {
    fn default() -> Self {
        Paths {
            proc_stat: "/proc/stat".into(),
            meminfo: "/proc/meminfo".into(),
            drm_root: "/sys/class/drm".into(),
            mangohud: mangohud_dir(),
        }
    }
}

/// Samples every 2s (5 s in battery mode) while Gaming is active and publishes `StatsChanged`.
/// While a game session is away the timer stops and the last value
/// stays published with `shown: false`, history and session kept; `None`
/// once neither game mode nor a session is left.
pub fn run(bus: Bus, cfg: Config) -> impl std::future::Future<Output = anyhow::Result<()>> {
    run_with(bus, cfg, Paths::default())
}

pub fn run_with(
    bus: Bus,
    cfg: Config,
    paths: Paths,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut st = State::new(bus, cfg, paths);
        loop {
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(ev) => st.on_event(ev),
                    Err(RecvError::Lagged(n)) => eprintln!("stats: bus lagged, skipped {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
                _ = tick(&mut st.timer) => st.on_tick(),
                _ = tick(&mut st.fps_timer) => st.on_fps_tick(),
            }
        }
    }
}

/// Never resolves while there is no timer.
async fn tick(timer: &mut Option<Interval>) {
    match timer {
        Some(t) => {
            t.tick().await;
        }
        None => std::future::pending().await,
    }
}

struct State {
    bus: Bus,
    cfg: Config,
    paths: Paths,
    monitors: Vec<Monitor>,
    roles: Roles,
    game_monitor: Option<String>,
    /// Game mode is on; the timer runs only then.
    gaming: bool,
    session: Option<GameSession>,
    history: StatsHistory,
    timer: Option<Interval>,
    prev_cpu: Option<read::CpuTimes>,
    /// Last published value, so `None` is only published once.
    published: Option<Stats>,
    /// Bad GPU overrides already warned about (once each per lifetime).
    warned_gpu: std::collections::HashSet<String>,
    gpu_warnings: u32,
    /// FPS: the log reader, its timer (game mode only), the value.
    fps_reader: Option<fps::Reader>,
    fps_timer: Option<Interval>,
    fps: Option<Fps>,
    fps_ticks: u32,
    pace: Pace,
}

impl State {
    fn new(bus: Bus, cfg: Config, paths: Paths) -> State {
        State {
            fps_reader: paths.mangohud.clone().map(fps::Reader::new),
            fps_timer: None,
            fps: None,
            fps_ticks: 0,
            pace: Pace::new(false),
            bus,
            cfg,
            paths,
            monitors: Vec::new(),
            roles: Roles::default(),
            game_monitor: None,
            gaming: false,
            session: None,
            history: StatsHistory::default(),
            timer: None,
            prev_cpu: None,
            published: None,
            warned_gpu: Default::default(),
            gpu_warnings: 0,
        }
    }

    fn on_event(&mut self, ev: Event) {
        match ev {
            Event::Settings { feature, values } if feature == "stats" => {
                let gaming = spectra_core::reactions::get(&values, "panel", false);
                if gaming && !self.gaming {
                    self.gaming = true;
                    self.start_timers();
                    self.prev_cpu = self.read_cpu();
                    self.sample(None);
                } else if !gaming && self.gaming {
                    self.gaming = false;
                    self.timer = None;
                    self.fps_timer = None;
                    self.fps = None;
                    self.prev_cpu = None;
                    self.settle();
                }
            }
            Event::PowerChanged { now, .. } => {
                let pace = Pace::new(now.battery_mode);
                if pace != self.pace {
                    self.pace = pace;
                    if self.gaming {
                        self.start_timers();
                    }
                }
            }
            Event::GameSessionChanged(s) => {
                let key =
                    |s: &Option<GameSession>| s.as_ref().map(|s| (s.class.clone(), s.started));
                if key(&s) != key(&self.session) {
                    self.history = StatsHistory::default();
                    self.fps = None;
                    if let Some(r) = &mut self.fps_reader {
                        r.clear(
                            s.as_ref()
                                .and_then(|s| u32::try_from(s.pid).ok())
                                .filter(|p| *p != 0),
                        );
                    }
                }
                self.session = s;
                self.settle();
            }
            Event::WindowsChanged(snap) => {
                self.monitors = snap.monitors;
                self.replace();
            }
            Event::RolesChanged(r) => {
                self.roles = r;
                self.replace();
            }
            Event::GameChanged(game) => {
                // An away session keeps the panel's monitor for its return.
                match game {
                    Some(g) => self.game_monitor = Some(g.monitor),
                    None if self.session.is_none() => self.game_monitor = None,
                    None => {}
                }
                self.replace();
            }
            _ => {}
        }
    }

    /// The sample and FPS timers at the current pace, first tick one
    /// period from now.
    fn start_timers(&mut self) {
        let mut t =
            spectra_core::rt::time::interval_at(Instant::now() + self.pace.tick, self.pace.tick);
        t.set_missed_tick_behavior(MissedTickBehavior::Delay);
        self.timer = Some(t);
        if self.fps_reader.is_some() {
            self.fps_timer = Some(spectra_core::rt::time::interval(self.pace.fps_tick));
        }
    }

    /// Mode or session changed: republish what is kept, or clear it all.
    fn settle(&mut self) {
        if !self.gaming && self.session.is_none() {
            self.history = StatsHistory::default();
            self.emit(None);
        } else if let Some(p) = self.published.clone() {
            self.emit(Some(p));
        }
    }

    /// Monitors or game changed: re-place the panel right away.
    fn replace(&mut self) {
        if !self.gaming && self.session.is_none() {
            return;
        }
        let monitor = self.pick();
        match (&self.published, monitor) {
            (Some(p), Some(m)) if p.monitor == m => {}
            (Some(p), Some(m)) => {
                let moved = Stats {
                    monitor: m,
                    ..p.clone()
                };
                self.emit(Some(moved));
            }
            (None, Some(_)) if self.gaming => self.sample(None),
            (None, Some(_)) => {}
            (_, None) => self.emit(None),
        }
    }

    fn pick(&self) -> Option<String> {
        place::pick_monitor(
            &self.monitors,
            &self.roles,
            self.game_monitor.as_deref(),
            self.cfg.monitor.as_deref(),
        )
    }

    fn read_cpu(&self) -> Option<read::CpuTimes> {
        read::parse_cpu(&std::fs::read_to_string(&self.paths.proc_stat).ok()?)
    }

    fn on_tick(&mut self) {
        let now = self.read_cpu();
        let cpu = match (self.prev_cpu, now) {
            (Some(p), Some(n)) => read::cpu_percent(p, n),
            _ => None,
        };
        self.prev_cpu = now;
        self.sample(cpu);
    }

    fn warn_bad_gpu_override(&mut self) {
        let Some(name) = self.cfg.gpu.as_deref() else {
            return;
        };
        let Some(why) = read::override_problem(&self.paths.drm_root, name) else {
            return;
        };
        if self.warned_gpu.insert(name.to_string()) {
            self.gpu_warnings += 1;
            eprintln!("stats: gpu override {name:?} not usable ({why}); using auto-pick");
        }
    }

    /// Reads RAM and GPU, adds a history sample and publishes, or publishes
    /// `None` with no monitor.
    fn sample(&mut self, cpu: Option<f32>) {
        self.warn_bad_gpu_override();
        let Some(monitor) = self.pick() else {
            self.emit(None);
            return;
        };
        let ram = std::fs::read_to_string(&self.paths.meminfo)
            .ok()
            .and_then(|s| read::parse_ram(&s));
        let card = read::pick_card(&self.paths.drm_root, self.cfg.gpu.as_deref());
        let gpu = card.as_deref().and_then(read::read_busy);
        let gpu_detail = card.as_deref().and_then(gpu::read_detail);
        history::push(&mut self.history, cpu, gpu, ram);
        self.emit(Some(Stats {
            monitor,
            cpu,
            ram,
            gpu,
            shown: true,
            session: None,
            history: StatsHistory::default(),
            fps: None,
            gpu_detail,
        }));
    }

    /// Reads MangoHud's log; republishes once a second, or at once when
    /// FPS comes or goes.
    fn on_fps_tick(&mut self) {
        let Some(r) = &mut self.fps_reader else {
            return;
        };
        let f = r.poll(Instant::now());
        let flip = f.is_some() != self.fps.is_some();
        self.fps = f;
        self.fps_ticks = self.fps_ticks.wrapping_add(1);
        if (flip || self.fps_ticks.is_multiple_of(self.pace.fps_publish_every))
            && let Some(p) = self.published.clone()
        {
            self.emit(Some(p));
        }
    }

    /// Publishes, with `shown`, the session and the history filled in here.
    fn emit(&mut self, mut stats: Option<Stats>) {
        if stats.is_none() && self.published.is_none() {
            return;
        }
        if let Some(s) = &mut stats {
            s.shown = self.gaming;
            s.session.clone_from(&self.session);
            s.history.clone_from(&self.history);
            s.fps.clone_from(&self.fps);
            if self.published.as_ref() == Some(s) {
                return;
            }
        }
        self.published = stats.clone();
        self.bus.publish(Event::slice(stats));
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::Snapshot;
    use spectra_core::rt::time::timeout;
    use std::time::Duration;

    /// The panel setting, as the gaming mode holds it.
    fn panel(on: bool) -> Event {
        Event::Settings {
            feature: "stats".into(),
            values: [("panel".to_string(), on.into())].into(),
        }
    }

    fn mon(name: &str, x: i32, width: i32) -> Monitor {
        Monitor {
            name: name.into(),
            x,
            width,
            height: 1440,
            active_ws: 1,
            special_ws: None,
            description: String::new(),
            ..Default::default()
        }
    }

    fn snap() -> Snapshot {
        Snapshot {
            monitors: vec![
                mon("DP-2", -2560, 2560),
                mon("DP-1", 0, 3440),
                mon("DP-3", 3440, 2560),
            ],
            windows: vec![],
        }
    }

    fn fake() -> (tempfile::TempDir, Paths) {
        let d = tempfile::tempdir().unwrap();
        let p = Paths {
            proc_stat: d.path().join("stat"),
            meminfo: d.path().join("meminfo"),
            drm_root: d.path().join("drm"),
            mangohud: None,
        };
        std::fs::write(&p.proc_stat, "cpu  100 0 50 800 50 0 0 0 0 0\n").unwrap();
        std::fs::write(&p.meminfo, "MemTotal: 1000 kB\nMemAvailable: 600 kB\n").unwrap();
        (d, p)
    }

    async fn next_stats(
        rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>,
    ) -> Option<Stats> {
        loop {
            if let Some(s) = rx.recv().await.unwrap().part::<Option<Stats>>() {
                return s.clone();
            }
        }
    }

    #[spectra_core::rt::test(paused)]
    async fn gaming_publishes_then_clears() {
        let (_d, paths) = fake();
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(run_with(bus.clone(), Config::default(), paths));

        bus.publish(panel(true));
        bus.publish(Event::WindowsChanged(snap()));
        let first = timeout(Duration::from_millis(100), next_stats(&mut rx))
            .await
            .unwrap()
            .unwrap();
        assert_eq!(first.monitor, "DP-3");
        assert_eq!(first.cpu, None);
        assert_eq!(first.ram, Some(40.0));
        assert_eq!(first.gpu, None);

        // First timer tick: still no cpu delta available from identical files.
        let tick = timeout(Duration::from_millis(2100), next_stats(&mut rx))
            .await
            .unwrap()
            .unwrap();
        assert_eq!(tick.monitor, "DP-3");

        bus.publish(panel(false));
        let off = timeout(Duration::from_millis(100), next_stats(&mut rx))
            .await
            .unwrap();
        assert_eq!(off, None);
    }

    #[spectra_core::rt::test(paused)]
    async fn cpu_real_from_second_sample() {
        let (_d, paths) = fake();
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let proc_stat = paths.proc_stat.clone();
        spectra_core::rt::spawn(run_with(bus.clone(), Config::default(), paths));

        bus.publish(Event::WindowsChanged(snap()));
        bus.publish(panel(true));
        assert_eq!(next_stats(&mut rx).await.unwrap().cpu, None);
        std::fs::write(&proc_stat, "cpu  150 0 100 850 50 0 0 0 0 0\n").unwrap();
        // delta: total 150, idle 50 -> 66.67%
        let s = next_stats(&mut rx).await.unwrap();
        let cpu = s.cpu.unwrap();
        assert!((cpu - 66.666).abs() < 0.1, "{cpu}");
    }

    #[spectra_core::rt::test(paused)]
    async fn monitor_loss_publishes_none_once() {
        let (_d, paths) = fake();
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(run_with(bus.clone(), Config::default(), paths));

        bus.publish(Event::WindowsChanged(snap()));
        bus.publish(panel(true));
        assert!(next_stats(&mut rx).await.is_some());
        let mut one = snap();
        one.monitors.truncate(1);
        bus.publish(Event::WindowsChanged(one));
        assert_eq!(next_stats(&mut rx).await, None);
        // No further events, ticks included, while there is nowhere to show.
        let more = timeout(Duration::from_secs(5), next_stats(&mut rx)).await;
        assert!(more.is_err());
    }

    fn session(class: &str, started: u64, away: Option<u64>) -> Option<GameSession> {
        Some(GameSession {
            class: class.into(),
            pid: 0,
            started,
            away_since: away,
        })
    }

    fn game(monitor: &str) -> Option<spectra_core::model::Game> {
        Some(spectra_core::model::Game {
            class: "steam_app_1".into(),
            monitor: monitor.into(),
        })
    }

    #[spectra_core::rt::test(paused)]
    async fn away_session_keeps_history_and_resumes() {
        let (_d, paths) = fake();
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(run_with(bus.clone(), Config::default(), paths));

        bus.publish(Event::WindowsChanged(snap()));
        bus.publish(Event::GameSessionChanged(session("steam_app_1", 10, None)));
        bus.publish(Event::GameChanged(game("DP-1")));
        bus.publish(panel(true));
        let mut s = next_stats(&mut rx).await.unwrap();
        while s.history.ram.len() < 3 {
            s = next_stats(&mut rx).await.unwrap();
        }
        assert!(s.shown);
        assert_eq!(s.session.as_ref().unwrap().started, 10);

        // Minimized: the session is away, game mode ends.
        bus.publish(Event::GameSessionChanged(session(
            "steam_app_1",
            10,
            Some(20),
        )));
        bus.publish(Event::GameChanged(None));
        bus.publish(panel(false));
        let mut away = next_stats(&mut rx).await.unwrap();
        while away.shown {
            away = next_stats(&mut rx).await.unwrap();
        }
        assert_eq!(away.monitor, "DP-3");
        assert_eq!(away.history.ram.len(), 3);
        // No sampling while away.
        let quiet = timeout(Duration::from_secs(60), next_stats(&mut rx)).await;
        assert!(quiet.is_err());

        // Back: same session, the history goes on from where it was.
        bus.publish(Event::GameSessionChanged(session("steam_app_1", 10, None)));
        bus.publish(Event::GameChanged(game("DP-1")));
        bus.publish(panel(true));
        let mut back = next_stats(&mut rx).await.unwrap();
        while !back.shown || back.history.ram.len() < 4 {
            back = next_stats(&mut rx).await.unwrap();
        }
        assert_eq!(back.history.ram.len(), 4);

        // The session ends while away: everything clears.
        bus.publish(Event::GameSessionChanged(session(
            "steam_app_1",
            10,
            Some(30),
        )));
        bus.publish(panel(false));
        bus.publish(Event::GameSessionChanged(None));
        let mut end = next_stats(&mut rx).await;
        while end.is_some() {
            end = next_stats(&mut rx).await;
        }
    }

    #[spectra_core::rt::test(paused)]
    async fn fps_from_mangohud_log_while_gaming() {
        let (d, mut paths) = fake();
        let dir = d.path().join("mangohud");
        paths.mangohud = Some(dir.clone());
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(run_with(bus.clone(), Config::default(), paths));
        bus.publish(Event::WindowsChanged(snap()));
        bus.publish(panel(true));
        assert_eq!(next_stats(&mut rx).await.unwrap().fps, None);
        let log = dir.join("Game_1.csv");
        std::fs::write(&log, "fps,frametime\n").unwrap();
        spectra_core::rt::time::sleep(Duration::from_millis(300)).await;
        use std::io::Write;
        let mut f = std::fs::OpenOptions::new().append(true).open(&log).unwrap();
        f.write_all(b"144,6.9\n").unwrap();
        let s = timeout(Duration::from_secs(2), async {
            loop {
                let s = next_stats(&mut rx).await.unwrap();
                if s.fps.is_some() {
                    return s;
                }
            }
        })
        .await
        .unwrap();
        assert_eq!(s.fps.unwrap().fps, 144.0);
        // No new rows: it goes after 2 s, published at once.
        let gone = timeout(Duration::from_secs(4), async {
            loop {
                if next_stats(&mut rx).await.unwrap().fps.is_none() {
                    return;
                }
            }
        })
        .await;
        assert!(gone.is_ok());
    }

    #[spectra_core::rt::test(paused)]
    async fn new_session_starts_a_new_history() {
        let (_d, paths) = fake();
        let mut st = State::new(Bus::new(), Config::default(), paths);
        st.monitors = snap().monitors;
        st.on_event(Event::GameSessionChanged(session("a", 1, None)));
        st.on_event(panel(true));
        st.on_tick();
        assert_eq!(st.history.ram.len(), 2);
        st.on_event(Event::GameSessionChanged(session("b", 5, None)));
        assert!(st.history.ram.is_empty());
        assert_eq!(
            st.published.as_ref().unwrap().session,
            session("b", 5, None)
        );
    }

    fn battery(on: bool) -> Event {
        let now = spectra_core::model::PowerInfo {
            present: true,
            on_battery: on,
            battery_mode: on,
            ..Default::default()
        };
        Event::PowerChanged {
            before: None,
            now: Box::new(now),
        }
    }

    #[spectra_core::rt::test(paused)]
    async fn battery_mode_samples_every_5_s() {
        let (_d, paths) = fake();
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let meminfo = paths.meminfo.clone();
        spectra_core::rt::spawn(run_with(bus.clone(), Config::default(), paths));

        bus.publish(Event::WindowsChanged(snap()));
        bus.publish(panel(true));
        assert!(next_stats(&mut rx).await.is_some());
        bus.publish(battery(true));
        // A changed reading, so every sample publishes.
        let mut ram = 500;
        let mut sample_in = async |rx: &mut _| {
            ram -= 10;
            std::fs::write(
                &meminfo,
                format!("MemTotal: 1000 kB\nMemAvailable: {ram} kB\n"),
            )
            .unwrap();
            let t = Instant::now();
            next_stats(rx).await;
            t.elapsed()
        };
        let slow = sample_in(&mut rx).await;
        assert!(slow > Duration::from_millis(4900), "{slow:?}");
        bus.publish(battery(false));
        let fast = sample_in(&mut rx).await;
        assert!(fast <= Duration::from_millis(2100), "{fast:?}");
    }

    #[spectra_core::rt::test(paused)]
    async fn inactive_publishes_nothing() {
        let (_d, paths) = fake();
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(run_with(bus.clone(), Config::default(), paths));

        bus.publish(Event::WindowsChanged(snap()));
        let r = timeout(Duration::from_millis(300), next_stats(&mut rx)).await;
        assert!(r.is_err());
    }

    #[spectra_core::rt::test]
    async fn bad_gpu_override_warns_once() {
        let (_d, paths) = fake();
        let cfg = Config {
            gpu: Some("card9".into()),
            ..Config::default()
        };
        let mut st = State::new(Bus::new(), cfg, paths);
        st.monitors = snap().monitors;
        st.sample(None);
        st.sample(None);
        assert_eq!(st.gpu_warnings, 1);
    }
}

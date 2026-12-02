//! Wallpaper module: config, image scan, per-monitor resolution.

pub mod feature;
pub use feature::WallpaperFeature;

mod config;
pub mod resolve;
pub mod scan;
pub mod sets;
pub mod thumbs;
mod warn;

pub use config::{Config, Override, Picks, Rotation};

use std::future::Future;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Exposure, Mode, Monitor, Roles, WallpaperList, WallpaperMap};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::time::Instant;

struct State {
    cfg: Config,
    state_path: PathBuf,
    picks: Picks,
    list: WallpaperList,
    monitors: Vec<Monitor>,
    roles: Roles,
    /// `wallpaper.image` as the modes resolve it (127).
    image: Option<String>,
    /// `wallpaper.group`: the set a mode holds (136), and whether the
    /// first settings came yet.
    group: Option<String>,
    group_seen: bool,
    /// `privacy.share_wallpaper`: sharing held without a share seen yet.
    share_safe: bool,
    exposure: Exposure,
    /// A monitor share is on, or ended less than `share_linger_s` ago.
    shared: bool,
    /// When `shared` ends; `None` while a share is on or nothing lingers.
    linger_until: Option<Instant>,
    map: Option<WallpaperMap>,
    next_tick: Option<Instant>,
    rng: fastrand::Rng,
    /// The thumbnail cache (none: `thumbnails = false`, or no cache dir).
    thumbs: Option<thumbs::ThumbCache>,
    /// Thumbnails still to make, in list order.
    pending: Vec<thumbs::Job>,
}

impl State {
    /// Any monitor exposed turns every monitor safe at once; the last one
    /// clearing starts the linger. Window shares expose nothing.
    fn on_exposure(&mut self, e: Exposure) {
        if e.all || !e.monitors.is_empty() {
            self.shared = true;
            self.linger_until = None;
        } else if self.shared && self.linger_until.is_none() {
            if self.cfg.share_linger_s == 0 {
                self.shared = false;
            } else {
                self.linger_until =
                    Some(Instant::now() + Duration::from_secs(self.cfg.share_linger_s));
            }
        }
        self.exposure = e;
    }

    fn end_linger(&mut self) {
        self.linger_until = None;
        self.shared = false;
    }

    /// `spectra mode sharing on` with no share detected also counts.
    fn safe(&self) -> bool {
        self.shared || (self.share_safe && !self.exposure.held)
    }

    fn rescan(&mut self, bus: &Bus) {
        let private = self.cfg.private_folders(&self.picks);
        let list = scan::scan(&self.cfg.dir_path(), &private);
        self.update_list(list, bus);
    }

    /// The list with its thumbnails filled in, published when it changed; a
    /// changed list also prunes the cache.
    fn update_list(&mut self, mut list: WallpaperList, bus: &Bus) {
        self.decorate(&mut list);
        if let Some(t) = &self.thumbs {
            self.pending = t.fill(&mut list);
        }
        if list != self.list {
            if let Some(t) = &self.thumbs
                && (list.items.len() != self.list.items.len()
                    || list
                        .items
                        .iter()
                        .zip(&self.list.items)
                        .any(|(a, b)| a.path != b.path))
            {
                t.prune(&list);
            }
            self.list = list;
            bus.publish(Event::WallpaperListChanged(Arc::new(self.list.clone())));
        }
    }

    /// A batch of thumbnails made: failures are not tried again this run,
    /// the list shows the new ones.
    fn thumbs_made(&mut self, made: Vec<(String, bool)>, bus: &Bus) {
        if let Some(t) = &mut self.thumbs {
            for (key, ok) in made {
                if !ok {
                    t.failed(key);
                }
            }
        }
        self.update_list(self.list.clone(), bus);
    }

    /// The next batch of thumbnails, made on the blocking pool (a few
    /// threads, so the daemon stays responsive and the CPU is not taken).
    fn next_thumbs(&mut self) -> Option<JoinHandle<Vec<(String, bool)>>> {
        let t = self.thumbs.as_ref()?;
        if self.pending.is_empty() {
            return None;
        }
        let workers = std::thread::available_parallelism().map_or(1, |n| (n.get() / 2).clamp(1, 4));
        let batch: Vec<_> = self
            .pending
            .drain(..self.pending.len().min(workers * 2))
            .collect();
        let dir = t.dir().to_path_buf();
        Some(spectra_core::rt::spawn_blocking(move || {
            thumbs::ThumbCache::make(&dir, batch, workers)
        }))
    }

    fn resolve(&mut self, bus: &Bus) {
        // No monitors known yet (just started, or restarted by a config
        // reload): an empty map would blank every wallpaper until the
        // first window snapshot, so publish nothing until then.
        if self.monitors.is_empty() && self.map.is_none() {
            return;
        }
        let map = resolve::resolve(
            &self.cfg,
            &self.picks,
            &self.monitors,
            &self.roles,
            self.image.as_deref(),
            self.safe(),
            &|p| p.is_file(),
        );
        if self.map.as_ref() != Some(&map) {
            self.map = Some(map.clone());
            bus.publish(Event::slice(map));
        }
    }

    fn save(&self) {
        spectra_core::choices::save(&self.state_path, &self.picks, "wallpaper");
    }

    /// The choices the picker shows: the wallpaper per mode, the private
    /// folders and which of them the config set.
    fn decorate(&self, list: &mut WallpaperList) {
        list.modes = self
            .cfg
            .mode_paths(&self.picks)
            .into_iter()
            .map(|(m, p)| (m, p.to_string_lossy().into_owned()))
            .collect();
        list.private = self.cfg.private_folders(&self.picks);
        list.private_config = self.cfg.private.clone();
        list.choices = self.cfg.picker_choices;
        let private = self.cfg.private_folders(&self.picks);
        list.sets = sets::wire(
            &self.sets(),
            &self.monitors,
            &self.roles,
            &self.cfg.dir_path(),
            &private,
        );
        list.set = self.active_set();
    }

    /// Monitors plugged, unplugged or moved, or roles changed: the sets are
    /// placed again.
    fn layout_changed(&mut self, bus: &Bus) {
        self.follow_monitors(bus);
        self.update_list(self.list.clone(), bus);
    }

    /// `[wallpaper] picker_choices` off: the picker's choices are ignored.
    fn choices_on(&self, msg: &str) -> bool {
        if !self.cfg.picker_choices {
            eprintln!("wallpaper: {msg} ignored ([wallpaper] picker_choices is off)");
        }
        self.cfg.picker_choices
    }

    /// The picker's "Use for sharing" (any mode); `None`: back to the config.
    fn set_mode(&mut self, mode: Mode, path: Option<String>, bus: &Bus) {
        if !self.choices_on("wallpaper_mode") {
            return;
        }
        match path {
            Some(p) if Path::new(&p).is_file() => {
                self.picks.modes.insert(mode, p);
            }
            Some(p) => {
                eprintln!("wallpaper: {p} not found");
                return;
            }
            None => {
                self.picks.modes.remove(&mode);
            }
        }
        self.save();
        self.update_list(self.list.clone(), bus);
    }

    /// The picker's "Private folder". A folder the config makes private
    /// stays private.
    fn set_private(&mut self, folder: &str, on: bool, bus: &Bus) {
        if !self.choices_on("wallpaper_private") {
            return;
        }
        let folder = folder.trim_end_matches('/');
        if folder.is_empty() || !config::plain_relative(folder) {
            eprintln!("wallpaper: {folder:?} is not a folder under dir");
            return;
        }
        if on {
            if !self.cfg.dir_path().join(folder).is_dir() {
                eprintln!("wallpaper: {folder} is not a folder under dir");
                return;
            }
            if !self.picks.private.iter().any(|p| p == folder) {
                self.picks.private.push(folder.into());
            }
        } else {
            if self.cfg.private.iter().any(|p| p == folder) {
                eprintln!("wallpaper: {folder} is private in the config");
            }
            self.picks.private.retain(|p| p != folder);
        }
        self.save();
        self.rescan(bus);
    }

    fn restart_timer(&mut self) {
        self.next_tick = self
            .cfg
            .rotation
            .enable
            .then(|| Instant::now() + Duration::from_secs(self.cfg.rotation.minutes * 60));
    }

    fn set(&mut self, path: &str, monitor: Option<&str>) {
        if !Path::new(path).is_file() {
            eprintln!("wallpaper: {path} not found");
            return;
        }
        match monitor {
            None => {
                self.picks.default = Some(path.to_string());
                self.picks.monitors.clear();
            }
            Some(spec) => {
                let names = resolve::targets(spec, &self.monitors, &self.roles);
                if names.is_empty() {
                    eprintln!("wallpaper: {spec} matches no monitor");
                    return;
                }
                for n in names {
                    self.picks.monitors.insert(n, path.to_string());
                }
            }
        }
        self.save();
        self.restart_timer();
    }

    /// The default pick, else `default` from config.
    fn current_default(&self) -> Option<String> {
        self.picks.default.clone().or_else(|| {
            self.cfg
                .default
                .as_deref()
                .map(|d| self.cfg.abs(d).to_string_lossy().into_owned())
        })
    }

    /// A rotation tick: the same as random, so a set's per-monitor picks
    /// don't hide it; nothing to pick stays silent (no notice every tick).
    fn rotate(&mut self, bus: &Bus) {
        self.random(bus, false);
        self.restart_timer();
    }

    /// `WallpaperRandom` (launcher, CLI): one new picture on every monitor,
    /// as a pick for all; per-monitor picks (a set) would otherwise hide a
    /// new default. Nothing to pick is a `notice`, not silence.
    fn random(&mut self, bus: &Bus, notice: bool) {
        self.rescan(bus);
        let default: Vec<String> = self.current_default().into_iter().collect();
        let mut shown: Vec<String> = self
            .monitors
            .iter()
            .filter_map(|m| self.picked(&m.name))
            .collect();
        shown.extend(default.iter().cloned());
        let folder = self.cfg.rotation.folder.clone();
        let pick = resolve::rotation_pick(&self.list, &folder, &shown, &mut self.rng)
            .or_else(|| resolve::rotation_pick(&self.list, &folder, &default, &mut self.rng));
        match pick {
            Some(p) => self.set(&p, None),
            None => {
                let from = if folder.is_empty() {
                    self.cfg.dir_path().display().to_string()
                } else {
                    format!("{folder} under {}", self.cfg.dir_path().display())
                };
                eprintln!("wallpaper: random: no other picture in {from}");
                if !notice {
                    return;
                }
                bus.publish(Event::Notice {
                    summary: "Wallpaper: nothing to pick".into(),
                    body: format!("No other non-private picture in {from}."),
                });
            }
        }
    }
}

/// `thumbs_dir`: where the picker's thumbnails are cached
/// (`$XDG_CACHE_HOME/spectra/wallpaper-thumbs`); none or `thumbnails = false`:
/// no cache.
pub fn run(
    bus: Bus,
    cfg: Config,
    state_path: PathBuf,
    thumbs_dir: Option<PathBuf>,
) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        if !cfg.enable {
            bus.publish(Event::WallpaperListChanged(Arc::new(
                WallpaperList::default(),
            )));
            bus.publish(Event::slice(WallpaperMap::new()));
            while !matches!(rx.recv().await, Err(RecvError::Closed)) {}
            return Ok(());
        }
        warn::warn_missing(&cfg, &bus);
        let mut st = State {
            picks: spectra_core::choices::load(&state_path, "wallpaper"),
            list: WallpaperList::default(),
            monitors: Vec::new(),
            roles: Roles::default(),
            image: None,
            group: None,
            group_seen: false,
            share_safe: false,
            exposure: Exposure::default(),
            shared: false,
            linger_until: None,
            map: None,
            next_tick: None,
            rng: fastrand::Rng::new(),
            thumbs: thumbs_dir
                .filter(|_| cfg.thumbnails)
                .map(thumbs::ThumbCache::new),
            pending: Vec::new(),
            cfg,
            state_path,
        };
        let mut first = scan::scan(&st.cfg.dir_path(), &st.cfg.private_folders(&st.picks));
        st.decorate(&mut first);
        if let Some(t) = &st.thumbs {
            st.pending = t.fill(&mut first);
            t.prune(&first);
        }
        st.list = first;
        bus.publish(Event::WallpaperListChanged(Arc::new(st.list.clone())));
        // The batch of thumbnails being made (owned here, not by `st`, so the
        // select below can await it beside the timers that borrow `st`).
        let mut job = None;
        st.resolve(&bus);
        st.restart_timer();
        loop {
            if job.is_none() {
                job = st.next_thumbs();
            }
            let made = async {
                match job.as_mut() {
                    Some(h) => h.await,
                    None => std::future::pending().await,
                }
            };
            let tick = async {
                match st.next_tick {
                    Some(t) => spectra_core::rt::time::sleep_until(t).await,
                    None => std::future::pending().await,
                }
            };
            let linger = async {
                match st.linger_until {
                    Some(t) => spectra_core::rt::time::sleep_until(t).await,
                    None => std::future::pending().await,
                }
            };
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::WindowsChanged(s)) => {
                        let moved = layout(&s.monitors) != layout(&st.monitors);
                        st.monitors = s.monitors.clone();
                        if moved {
                            st.layout_changed(&bus);
                        }
                    }
                    Ok(Event::RolesChanged(r)) => {
                        st.roles = r;
                        st.layout_changed(&bus);
                    }
                    Ok(Event::Client(ClientMsg::WallpaperSets { op, name, seed })) => st.on_sets(op, name, seed, &bus),
                    Ok(Event::Settings { feature, values }) if feature == "wallpaper" => {
                        st.image = values.get("image").and_then(|v| v.as_str()).map(String::from);
                        st.on_group(values.get("group").and_then(|v| v.as_str()).map(String::from), &bus);
                    }
                    Ok(Event::Settings { feature, values }) if feature == "privacy" => {
                        st.share_safe = spectra_core::reactions::get(&values, "share_wallpaper", false);
                    }
                    Ok(Event::Action { kind, params, cause }) if kind == "wallpaper.set" => {
                        // The picture is a soft reference (127): checked now, not in the config.
                        let r = serde_json::from_value::<feature::SetParams>(params)
                            .map_err(|e| e.to_string())
                            .and_then(|p| {
                                let path = st.cfg.abs(&p.path);
                                if path.is_file() {
                                    Ok((path, p.monitor))
                                } else {
                                    Err(format!("{} does not exist (yet)", path.display()))
                                }
                            });
                        match r {
                            Ok((path, monitor)) => st.set(&path.to_string_lossy(), monitor.as_deref()),
                            Err(e) => bus.publish(Event::ActionFailed {
                                rule: cause.last().cloned().unwrap_or_default(),
                                error: format!("wallpaper.set: {e}"),
                            }),
                        }
                    }
                    Ok(Event::ShareExposure(e)) => st.on_exposure(e),
                    Ok(Event::Client(ClientMsg::Wallpaper { path, monitor })) => st.set(&path, monitor.as_deref()),
                    Ok(Event::Client(ClientMsg::WallpaperRandom)) => st.random(&bus, true),
                    Ok(Event::Client(ClientMsg::Wallpapers)) => st.rescan(&bus),
                    Ok(Event::Client(ClientMsg::WallpaperMode { mode, path })) => st.set_mode(mode, path, &bus),
                    Ok(Event::Client(ClientMsg::WallpaperPrivate { folder, on })) => st.set_private(&folder, on, &bus),
                    Ok(_) => continue,
                    Err(RecvError::Lagged(n)) => {
                        eprintln!("wallpaper: bus lagged, skipped {n} events; hiding all");
                        st.on_exposure(Exposure { held: true, all: true, monitors: Vec::new() });
                    }
                    Err(RecvError::Closed) => return Ok(()),
                },
                () = tick => st.rotate(&bus),
                () = linger => st.end_linger(),
                r = made => {
                    job = None;
                    st.thumbs_made(r.unwrap_or_default(), &bus);
                }
            }
            st.resolve(&bus);
        }
    }
}

/// What placing a set depends on (window events change the rest often).
fn layout(ms: &[Monitor]) -> Vec<(&str, i32, i32)> {
    ms.iter().map(|m| (m.name.as_str(), m.x, m.width)).collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::Fit;

    fn cfg(t: &str) -> Config {
        toml::from_str(t).unwrap()
    }

    #[test]
    fn config_defaults() {
        let c = cfg("");
        assert!(c.enable);
        assert_eq!(c.dir, "~/Pictures/Wallpapers");
        assert_eq!(c.fit, Fit::Cover);
        assert_eq!(c.rotation.minutes, 30);
        assert_eq!(c.share_linger_s, 0);
        assert!(c.modes.is_empty());
        c.validate().unwrap();
    }

    #[test]
    fn config_modes_keys() {
        let c = cfg("[modes]\ngaming = \"g.jpg\"");
        assert_eq!(c.modes[&Mode::Gaming], "g.jpg");
        assert!(
            toml::from_str::<Config>("[modes]\nfoo = \"x\"").is_ok(),
            "a user mode"
        );
        assert!(toml::from_str::<Config>("[modes]\nFoo = \"x\"").is_err());
    }

    #[test]
    fn validate_rejects() {
        for (t, want) in [
            ("rotation = { minutes = 0 }", "wallpaper: rotation.minutes"),
            (
                "rotation = { minutes = 1441 }",
                "wallpaper: rotation.minutes",
            ),
            ("share_linger_s = 3601", "wallpaper: share_linger_s"),
            ("private = [\"../x\"]", "wallpaper: private"),
            ("private = [\"/abs\"]", "wallpaper: private"),
            ("private = [\"./x\"]", "wallpaper: private"),
            ("private = [\".\"]", "wallpaper: private"),
            (
                "rotation = { folder = \"./sub\" }",
                "wallpaper: rotation.folder",
            ),
            (
                "private = [\"nsfw\"]\nrotation = { folder = \"nsfw/a\" }",
                "wallpaper: rotation.folder",
            ),
            (
                "[[monitors]]\nmatch = \"desc:\"",
                "wallpaper.monitors[0]: match",
            ),
        ] {
            let err = cfg(t).validate().unwrap_err().to_string();
            assert!(err.starts_with(want), "{t}: {err}");
        }
    }

    #[test]
    fn abs_paths() {
        let c = cfg("dir = \"/w\"");
        assert_eq!(c.abs("a.jpg"), PathBuf::from("/w/a.jpg"));
        assert_eq!(c.abs("/x.jpg"), PathBuf::from("/x.jpg"));
        let c = cfg("dir = \"~/W\"");
        let p = c.dir_path();
        assert!(p.ends_with("W"));
        assert!(!p.to_string_lossy().starts_with('~'));
    }

    use spectra_core::model::Snapshot;
    use spectra_core::rt::sync::broadcast::Receiver;
    use spectra_core::rt::time::{advance, sleep};

    fn mon(name: &str) -> Monitor {
        Monitor {
            name: name.into(),
            x: 0,
            width: 1,
            height: 1,
            active_ws: 1,
            special_ws: None,
            description: String::new(),
            ..Default::default()
        }
    }

    fn windows(names: &[&str]) -> Event {
        Event::WindowsChanged(Snapshot {
            monitors: names.iter().map(|n| mon(n)).collect(),
            windows: Vec::new(),
        })
    }

    struct Env {
        dir: tempfile::TempDir,
        bus: Bus,
        rx: Receiver<Event>,
        state: PathBuf,
    }

    impl Env {
        fn img(&self, name: &str) -> String {
            let p = self.dir.path().join("w").join(name);
            std::fs::create_dir_all(p.parent().unwrap()).unwrap();
            std::fs::write(&p, "x").unwrap();
            p.to_string_lossy().into_owned()
        }
        fn cfg(&self, extra: &str) -> Config {
            let dir = self.dir.path().join("w");
            toml::from_str(&format!("dir = {:?}\n{extra}", dir.to_string_lossy())).unwrap()
        }
        fn start(&self, cfg: Config) -> spectra_core::rt::JoinHandle<anyhow::Result<()>> {
            spectra_core::rt::spawn(run(self.bus.clone(), cfg, self.state.clone(), None))
        }
        async fn next_list(&mut self) {
            while !matches!(
                self.rx.recv().await.unwrap(),
                Event::WallpaperListChanged(_)
            ) {}
        }
        async fn next_map(&mut self) -> Arc<WallpaperMap> {
            loop {
                if let Some(m) = self.rx.recv().await.unwrap().part::<WallpaperMap>() {
                    return Arc::new(m.clone());
                }
            }
        }
        fn drain_maps(&mut self) -> Vec<Arc<WallpaperMap>> {
            let mut out = Vec::new();
            while let Ok(ev) = self.rx.try_recv() {
                if let Some(m) = ev.part::<WallpaperMap>() {
                    out.push(Arc::new(m.clone()));
                }
            }
            out
        }
    }

    fn env() -> Env {
        let dir = tempfile::tempdir().unwrap();
        let bus = Bus::new();
        let rx = bus.subscribe();
        let state = dir.path().join("wallpaper.json");
        Env {
            dir,
            bus,
            rx,
            state,
        }
    }

    fn path<'a>(m: &'a WallpaperMap, n: &str) -> Option<&'a str> {
        m[n].path.as_deref()
    }

    #[spectra_core::rt::test]
    async fn publishes_on_start() {
        let mut e = env();
        let a = e.img("a.jpg");
        let task = e.start(e.cfg("default = \"a.jpg\""));
        // Started (the list is out), but no map before monitors are known
        // (an empty map would blank every wallpaper on a reload).
        e.next_list().await;
        sleep(Duration::from_millis(50)).await;
        assert!(e.drain_maps().is_empty());
        e.bus.publish(windows(&["DP-1"]));
        assert_eq!(path(&*e.next_map().await, "DP-1"), Some(a.as_str()));
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn disabled_publishes_empty_once() {
        let mut e = env();
        e.img("a.jpg");
        let task = e.start(e.cfg("enable = false\ndefault = \"a.jpg\""));
        assert!(e.next_map().await.is_empty());
        e.bus.publish(windows(&["DP-1"]));
        e.bus.publish(Event::Client(ClientMsg::WallpaperRandom));
        sleep(Duration::from_millis(50)).await;
        assert!(e.drain_maps().is_empty());
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn set_all_clears_pins() {
        let mut e = env();
        let a = e.img("a.jpg");
        let b = e.img("b.jpg");
        let task = e.start(e.cfg(""));
        e.bus.publish(windows(&["DP-1", "DP-3"]));
        e.next_map().await;
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: a.clone(),
            monitor: Some("DP-1".into()),
        }));
        let m = e.next_map().await;
        assert_eq!(path(&m, "DP-1"), Some(a.as_str()));
        assert_eq!(path(&m, "DP-3"), None);
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: b.clone(),
            monitor: None,
        }));
        let m = e.next_map().await;
        assert_eq!(path(&m, "DP-1"), Some(b.as_str()));
        assert_eq!(path(&m, "DP-3"), Some(b.as_str()));
        let saved: Picks =
            serde_json::from_str(&std::fs::read_to_string(&e.state).unwrap()).unwrap();
        assert!(saved.monitors.is_empty());
        assert_eq!(saved.default, Some(b));
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn set_missing_file_ignored() {
        let mut e = env();
        let a = e.img("a.jpg");
        let task = e.start(e.cfg("default = \"a.jpg\""));
        e.bus.publish(windows(&["DP-1"]));
        e.next_map().await;
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: "/nonexistent/x.jpg".into(),
            monitor: None,
        }));
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: a.clone(),
            monitor: Some("DP-9".into()),
        }));
        e.bus.publish(windows(&["DP-1", "DP-2"]));
        let m = e.next_map().await;
        assert_eq!(m.len(), 2, "first change after the ignored sets");
        assert_eq!(path(&m, "DP-1"), Some(a.as_str()));
        assert!(!e.state.exists());
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn exposure_switches_and_restores() {
        let mut e = env();
        let a = e.img("a.jpg");
        let s = e.img("safe.jpg");
        let task = e.start(
            e.cfg("default = \"a.jpg\"\nshare_linger_s = 0\n[modes]\nsharing = \"safe.jpg\""),
        );
        e.bus.publish(windows(&["DP-1", "DP-3"]));
        e.next_map().await;
        e.bus.publish(Event::ShareExposure(Exposure {
            held: true,
            all: false,
            monitors: vec!["DP-1".into()],
        }));
        let m = e.next_map().await;
        assert_eq!(path(&m, "DP-1"), Some(s.as_str()));
        assert_eq!(
            path(&m, "DP-3"),
            Some(s.as_str()),
            "every monitor, not just the shared one"
        );
        e.bus.publish(Event::ShareExposure(Exposure::default()));
        let m = e.next_map().await;
        assert_eq!(path(&m, "DP-1"), Some(a.as_str()));
        task.abort();
    }

    #[spectra_core::rt::test(paused)]
    async fn exposure_lingers() {
        let mut e = env();
        e.img("a.jpg");
        let s = e.img("safe.jpg");
        let task = e.start(
            e.cfg("default = \"a.jpg\"\nshare_linger_s = 30\n[modes]\nsharing = \"safe.jpg\""),
        );
        e.bus.publish(windows(&["DP-1"]));
        e.next_map().await;
        let on = Exposure {
            held: true,
            all: false,
            monitors: vec!["DP-1".into()],
        };
        e.bus.publish(Event::ShareExposure(on.clone()));
        assert_eq!(path(&*e.next_map().await, "DP-1"), Some(s.as_str()));
        // Preview stream ends, the real share starts 20 s later: never unsafe.
        e.bus.publish(Event::ShareExposure(Exposure::default()));
        sleep(Duration::from_secs(20)).await;
        e.bus.publish(Event::ShareExposure(on));
        sleep(Duration::from_millis(10)).await;
        assert!(e.drain_maps().is_empty());
        // Share ends: still safe at 29 s, restored by 31 s.
        e.bus.publish(Event::ShareExposure(Exposure::default()));
        sleep(Duration::from_secs(29)).await;
        assert!(e.drain_maps().is_empty());
        advance(Duration::from_secs(2)).await;
        sleep(Duration::from_millis(10)).await;
        let maps = e.drain_maps();
        assert_eq!(maps.len(), 1);
        assert_ne!(path(&maps[0], "DP-1"), Some(s.as_str()));
        task.abort();
    }

    #[spectra_core::rt::test(paused)]
    async fn rotation_ticks() {
        let mut e = env();
        let a = e.img("a.jpg");
        let b = e.img("b.jpg");
        let task = e.start(e.cfg("[rotation]\nenable = true\nminutes = 1"));
        e.bus.publish(windows(&["DP-1"]));
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: a.clone(),
            monitor: None,
        }));
        sleep(Duration::from_secs(1)).await;
        assert_eq!(
            path(e.drain_maps().last().unwrap(), "DP-1"),
            Some(a.as_str())
        );
        advance(Duration::from_secs(29)).await; // t = 30
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: a.clone(),
            monitor: None,
        }));
        sleep(Duration::from_millis(10)).await; // next tick now due at ~90
        advance(Duration::from_secs(40)).await; // t = 70: the old tick (60) is gone
        sleep(Duration::from_millis(10)).await;
        assert!(e.drain_maps().is_empty());
        advance(Duration::from_secs(15)).await; // t = 85
        sleep(Duration::from_millis(10)).await;
        assert!(e.drain_maps().is_empty());
        advance(Duration::from_secs(10)).await; // t = 95
        sleep(Duration::from_millis(10)).await;
        let maps = e.drain_maps();
        assert_eq!(path(maps.last().unwrap(), "DP-1"), Some(b.as_str()));
        let saved: Picks =
            serde_json::from_str(&std::fs::read_to_string(&e.state).unwrap()).unwrap();
        assert_eq!(saved.default, Some(b));
        task.abort();
    }

    #[spectra_core::rt::test(paused)]
    async fn random_works_without_rotation() {
        let mut e = env();
        let a = e.img("a.jpg");
        let b = e.img("b.jpg");
        let task = e.start(e.cfg(""));
        e.bus.publish(windows(&["DP-1"]));
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: a.clone(),
            monitor: None,
        }));
        e.next_map().await;
        e.next_map().await;
        e.bus.publish(Event::Client(ClientMsg::WallpaperRandom));
        assert_eq!(path(&*e.next_map().await, "DP-1"), Some(b.as_str()));
        advance(Duration::from_secs(3 * 3600)).await;
        sleep(Duration::from_millis(10)).await;
        assert!(e.drain_maps().is_empty(), "no timer when rotation is off");
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn random_replaces_monitor_picks() {
        // Every monitor has its own pick (e.g. from a set): the launcher's
        // random must still change what shows, on every monitor.
        let mut e = env();
        let a = e.img("a.jpg");
        let b = e.img("b.jpg");
        let c = e.img("c.jpg");
        let task = e.start(e.cfg(""));
        e.bus.publish(windows(&["DP-1", "DP-3"]));
        e.next_map().await;
        for (p, m) in [(&a, "DP-1"), (&b, "DP-3")] {
            e.bus.publish(Event::Client(ClientMsg::Wallpaper {
                path: p.clone(),
                monitor: Some(m.into()),
            }));
        }
        sleep(Duration::from_millis(50)).await;
        e.drain_maps();
        e.bus.publish(Event::Client(ClientMsg::WallpaperRandom));
        let m = spectra_core::rt::time::timeout(Duration::from_secs(2), e.next_map())
            .await
            .expect("random changed the wallpaper");
        // Not a picture already showing, and the same on both.
        assert_eq!(path(&m, "DP-1"), Some(c.as_str()));
        assert_eq!(path(&m, "DP-3"), Some(c.as_str()));
        task.abort();
    }

    #[spectra_core::rt::test(paused)]
    async fn rotation_replaces_monitor_picks() {
        // A set left a pick per monitor: a tick must still change what
        // every monitor shows (a new default alone would stay hidden).
        let mut e = env();
        let a = e.img("a.jpg");
        let b = e.img("b.jpg");
        let c = e.img("c.jpg");
        let task = e.start(e.cfg("[rotation]\nenable = true\nminutes = 1"));
        e.bus.publish(windows(&["DP-1", "DP-3"]));
        for (p, m) in [(&a, "DP-1"), (&b, "DP-3")] {
            e.bus.publish(Event::Client(ClientMsg::Wallpaper {
                path: p.clone(),
                monitor: Some(m.into()),
            }));
        }
        sleep(Duration::from_millis(10)).await;
        e.drain_maps();
        advance(Duration::from_secs(61)).await;
        sleep(Duration::from_millis(10)).await;
        let maps = e.drain_maps();
        let m = maps.last().expect("the tick changed the wallpaper");
        assert_eq!(path(m, "DP-1"), Some(c.as_str()));
        assert_eq!(path(m, "DP-3"), Some(c.as_str()));
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn random_without_candidates_is_a_notice() {
        let mut e = env();
        e.img("a.jpg");
        let task = e.start(e.cfg("default = \"a.jpg\""));
        e.bus.publish(windows(&["DP-1"]));
        e.next_map().await;
        e.bus.publish(Event::Client(ClientMsg::WallpaperRandom));
        let notice = spectra_core::rt::time::timeout(Duration::from_secs(2), async {
            loop {
                if let Event::Notice { summary, .. } = e.rx.recv().await.unwrap() {
                    return summary;
                }
            }
        })
        .await
        .expect("a notice when nothing can be picked");
        assert!(notice.contains("Wallpaper"), "{notice}");
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn random_skips_config_default() {
        // No picks: the config default is what shows, so random must not
        // pick it again.
        for _ in 0..10 {
            let mut e = env();
            e.img("a.jpg");
            let b = e.img("b.jpg");
            let task = e.start(e.cfg("default = \"a.jpg\""));
            e.bus.publish(windows(&["DP-1"]));
            e.next_map().await;
            e.bus.publish(Event::Client(ClientMsg::WallpaperRandom));
            // Picking `a` again would change nothing, so no map would come.
            let m = spectra_core::rt::time::timeout(Duration::from_secs(2), e.next_map())
                .await
                .expect("random changed the wallpaper");
            assert_eq!(path(&m, "DP-1"), Some(b.as_str()));
            task.abort();
        }
    }

    #[spectra_core::rt::test]
    async fn corrupt_picks_kept() {
        let mut e = env();
        e.img("a.jpg");
        std::fs::write(&e.state, "garbage").unwrap();
        let task = e.start(e.cfg(""));
        e.next_list().await;
        assert!(e.dir.path().join("wallpaper.json.corrupt").exists());
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn picks_survive_restart() {
        let mut e = env();
        let a = e.img("a.jpg");
        e.img("b.jpg");
        let task = e.start(e.cfg("default = \"b.jpg\""));
        e.bus.publish(windows(&["DP-1"]));
        e.next_map().await;
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: a.clone(),
            monitor: None,
        }));
        e.next_map().await;
        task.abort();
        let _ = task.await;
        let mut e2 = Env {
            rx: e.bus.subscribe(),
            ..e
        };
        let task = e2.start(e2.cfg("default = \"b.jpg\""));
        e2.bus.publish(windows(&["DP-1"]));
        assert_eq!(path(&*e2.next_map().await, "DP-1"), Some(a.as_str()));
        task.abort();
    }

    async fn list_where(
        rx: &mut Receiver<Event>,
        done: impl Fn(&WallpaperList) -> bool,
    ) -> Arc<WallpaperList> {
        loop {
            if let Event::WallpaperListChanged(l) = rx.recv().await.unwrap()
                && done(&l)
            {
                return l;
            }
        }
    }

    #[spectra_core::rt::test]
    async fn sharing_wallpaper_picked_and_remembered() {
        let mut e = env();
        let a = e.img("a.jpg");
        let s = e.img("safe.jpg");
        let task = e.start(e.cfg("default = \"a.jpg\"\npicker_choices = true"));
        e.bus.publish(windows(&["DP-1"]));
        e.next_map().await;
        e.bus.publish(Event::Client(ClientMsg::WallpaperMode {
            mode: Mode::Sharing,
            path: Some(s.clone()),
        }));
        let l = list_where(&mut e.rx, |l| !l.modes.is_empty()).await;
        assert_eq!(l.modes[&Mode::Sharing], s);
        e.bus.publish(Event::settings(
            "privacy",
            [("share_wallpaper", true.into())],
        ));
        assert_eq!(path(&*e.next_map().await, "DP-1"), Some(s.as_str()));
        task.abort();
        let _ = task.await;
        let picks: Picks = spectra_core::choices::load(&e.state, "t");
        assert_eq!(picks.modes[&Mode::Sharing], s);
        // Back to the config's (none): the normal wallpaper again.
        let mut e2 = Env {
            rx: e.bus.subscribe(),
            ..e
        };
        let task = e2.start(e2.cfg("default = \"a.jpg\"\npicker_choices = true"));
        e2.bus.publish(windows(&["DP-1"]));
        e2.bus.publish(Event::settings(
            "privacy",
            [("share_wallpaper", true.into())],
        ));
        e2.bus.publish(Event::Client(ClientMsg::WallpaperMode {
            mode: Mode::Sharing,
            path: None,
        }));
        list_where(&mut e2.rx, |l| l.modes.is_empty()).await;
        let m = loop {
            let m = e2.next_map().await;
            if path(&m, "DP-1") == Some(a.as_str()) {
                break m;
            }
        };
        assert_eq!(path(&m, "DP-1"), Some(a.as_str()));
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn folder_marked_private_at_runtime() {
        let mut e = env();
        e.img("a.jpg");
        e.img("nsfw/b.jpg");
        e.img("keep/c.jpg");
        let task = e.start(e.cfg("private = [\"keep\"]\npicker_choices = true"));
        e.next_list().await;
        e.bus.publish(Event::Client(ClientMsg::WallpaperPrivate {
            folder: "nsfw".into(),
            on: true,
        }));
        let l = list_where(&mut e.rx, |l| l.private.len() == 2).await;
        assert_eq!(l.private_config, vec!["keep"]);
        let private: Vec<_> = l
            .items
            .iter()
            .filter(|i| i.private)
            .map(|i| i.rel.as_str())
            .collect();
        assert_eq!(private, vec!["keep/c.jpg", "nsfw/b.jpg"]);
        // The config's stays; a path outside dir is refused.
        e.bus.publish(Event::Client(ClientMsg::WallpaperPrivate {
            folder: "keep".into(),
            on: false,
        }));
        e.bus.publish(Event::Client(ClientMsg::WallpaperPrivate {
            folder: "../x".into(),
            on: true,
        }));
        e.bus.publish(Event::Client(ClientMsg::WallpaperPrivate {
            folder: "nsfw".into(),
            on: false,
        }));
        let l = list_where(&mut e.rx, |l| l.private.len() == 1).await;
        assert_eq!(l.private, vec!["keep"]);
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn picker_choices_off_by_default_sets_picks_aside() {
        let mut e = env();
        let a = e.img("a.jpg");
        let s = e.img("safe.jpg");
        e.img("nsfw/b.jpg");
        let picks = Picks {
            modes: [(Mode::Sharing, s.clone())].into(),
            private: vec!["nsfw".into()],
            ..Picks::default()
        };
        spectra_core::choices::save(&e.state, &picks, "t");
        let cfg = e.cfg("default = \"a.jpg\"");
        assert!(!cfg.picker_choices);
        let task = e.start(cfg);
        let l = list_where(&mut e.rx, |_| true).await;
        assert!(!l.choices);
        assert!(
            l.modes.is_empty(),
            "the remembered sharing wallpaper set aside"
        );
        assert!(l.private.is_empty());
        assert!(l.items.iter().all(|i| !i.private));
        e.bus.publish(Event::Client(ClientMsg::WallpaperMode {
            mode: Mode::Sharing,
            path: Some(s.clone()),
        }));
        // The sharing wallpaper is what resolve uses too: the config's (none).
        let c = e.cfg("");
        assert!(c.mode_paths(&picks).is_empty());
        assert!(c.private_folders(&picks).is_empty());
        e.bus.publish(windows(&["DP-1"]));
        assert_eq!(path(&*e.next_map().await, "DP-1"), Some(a.as_str()));
        task.abort();
        let _ = task.await;
        let kept: Picks = spectra_core::choices::load(&e.state, "t");
        assert_eq!(kept, picks, "kept, not used");
    }

    #[spectra_core::rt::test]
    async fn missing_private_folder_is_a_notice() {
        let mut e = env();
        e.img("a.jpg");
        let task = e.start(e.cfg("private = [\"nsfw\"]"));
        let body = loop {
            if let Event::Notice { body, .. } = e.rx.recv().await.unwrap() {
                break body;
            }
        };
        assert!(body.contains("\"nsfw\""), "{body}");
        task.abort();
    }

    fn sets_msg(op: spectra_core::protocol::SetOp, name: Option<&str>) -> Event {
        Event::Client(ClientMsg::WallpaperSets {
            op,
            name: name.map(String::from),
            seed: None,
        })
    }

    fn desk_roles() -> Roles {
        Roles {
            main: Some("DP-1".into()),
            left_of_main: Some("DP-2".into()),
            ..Default::default()
        }
    }

    async fn shows(e: &mut Env, monitor: &str, want: &str) {
        loop {
            let m = e.next_map().await;
            if path(&m, monitor) == Some(want) {
                return;
            }
        }
    }

    fn group(name: Option<&str>) -> Event {
        Event::settings(
            "wallpaper",
            [("group", name.map_or(serde_json::Value::Null, Into::into))],
        )
    }

    /// `wallpaper.group` (136): applied on change, a hand pick stays until
    /// the next change, the picks from before come back, and a restart
    /// keeps what shows.
    #[spectra_core::rt::test]
    async fn a_held_set_applies_on_change_and_gives_the_picks_back() {
        let mut e = env();
        let a = e.img("a.jpg");
        let b = e.img("b.jpg");
        let n = e.img("n.jpg");
        let d = e.img("d.jpg");
        let cfg = format!(
            "[[sets]]\nname = \"Night\"\npictures = {{ main = {n:?} }}\n\
             [[sets]]\nname = \"Day\"\npictures = {{ main = {d:?} }}"
        );
        let task = e.start(e.cfg(&cfg));
        e.bus.publish(group(None));
        e.bus.publish(windows(&["DP-1"]));
        e.bus.publish(Event::RolesChanged(desk_roles()));
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: a.clone(),
            monitor: Some("DP-1".into()),
        }));
        shows(&mut e, "DP-1", &a).await;
        e.bus.publish(group(Some("Night")));
        shows(&mut e, "DP-1", &n).await;
        // By hand: stays (the same held name changes nothing).
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: b.clone(),
            monitor: Some("DP-1".into()),
        }));
        shows(&mut e, "DP-1", &b).await;
        e.bus.publish(group(Some("Night")));
        sleep(Duration::from_millis(50)).await;
        assert!(e.drain_maps().iter().all(|m| path(m, "DP-1") == Some(&b)));
        // A restart while Night is held keeps the hand pick.
        task.abort();
        let _ = task.await;
        let task = e.start(e.cfg(&cfg));
        e.bus.publish(windows(&["DP-1"]));
        e.bus.publish(Event::RolesChanged(desk_roles()));
        e.bus.publish(group(Some("Night")));
        shows(&mut e, "DP-1", &b).await;
        sleep(Duration::from_millis(50)).await;
        assert!(e.drain_maps().iter().all(|m| path(m, "DP-1") == Some(&b)));
        // The next scheduled change applies; none held: a, from before.
        e.bus.publish(group(Some("Day")));
        shows(&mut e, "DP-1", &d).await;
        e.bus.publish(group(None));
        shows(&mut e, "DP-1", &a).await;
        task.abort();
        let _ = task.await;
        let saved: Picks = spectra_core::choices::load(&e.state, "t");
        assert_eq!(saved.held_before, None);
        assert_eq!(saved.monitors["DP-1"], a);
    }

    #[spectra_core::rt::test]
    async fn sets_save_apply_change_and_step() {
        use spectra_core::protocol::SetOp;
        let mut e = env();
        let a = e.img("a.jpg");
        let b = e.img("b.jpg");
        let c = e.img("c.jpg");
        let task = e.start(e.cfg(&format!(
            "[[sets]]\nname = \"Declared\"\nseed = \"all\"\npictures = {{ main = {c:?}, left-of-main = {c:?} }}"
        )));
        e.bus.publish(windows(&["DP-1", "DP-2"]));
        e.bus.publish(Event::RolesChanged(desk_roles()));
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: a.clone(),
            monitor: Some("DP-1".into()),
        }));
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: b.clone(),
            monitor: Some("DP-2".into()),
        }));
        e.bus.publish(sets_msg(SetOp::Save, Some("Mine")));
        let l = list_where(&mut e.rx, |l| l.sets.len() == 2).await;
        let mine = l.sets.iter().find(|s| s.name == "Mine").unwrap();
        assert!(!mine.config);
        let keys: Vec<&str> = mine.pictures.iter().map(|p| p.monitor.as_str()).collect();
        assert_eq!(keys, ["main", "left-of-main"], "position keys");
        assert_eq!(mine.placed["DP-1"], a);
        assert_eq!(l.set.as_ref().unwrap().name, "Mine");
        assert!(l.sets.iter().find(|s| s.name == "Declared").unwrap().config);
        // Apply the declared one: both monitors.
        e.bus.publish(sets_msg(SetOp::Apply, Some("Declared")));
        let m = loop {
            let m = e.next_map().await;
            if path(&m, "DP-1") == Some(c.as_str()) && path(&m, "DP-2") == Some(c.as_str()) {
                break m;
            }
        };
        assert_eq!(m.len(), 2);
        // A pick by hand marks it changed.
        e.bus.publish(Event::Client(ClientMsg::Wallpaper {
            path: a.clone(),
            monitor: Some("DP-2".into()),
        }));
        e.bus.publish(Event::Client(ClientMsg::Wallpapers));
        let l = list_where(&mut e.rx, |l| {
            l.set.as_ref().is_some_and(|s| !s.changed.is_empty())
        })
        .await;
        assert_eq!(l.set.as_ref().unwrap().changed, ["DP-2"]);
        // Next goes from "Declared" to "Mine" (sorted by name).
        e.bus.publish(sets_msg(SetOp::Next, None));
        let l = list_where(&mut e.rx, |l| {
            l.set.as_ref().is_some_and(|s| s.name == "Mine")
        })
        .await;
        assert!(l.set.as_ref().unwrap().changed.is_empty());
        // The config's can't be deleted; a saved one can.
        e.bus.publish(sets_msg(SetOp::Delete, Some("Declared")));
        e.bus.publish(sets_msg(SetOp::Delete, Some("Mine")));
        let l = list_where(&mut e.rx, |l| l.sets.len() == 1).await;
        assert_eq!(l.sets[0].name, "Declared");
        assert!(l.set.is_none());
        task.abort();
        let _ = task.await;
        let saved: Picks = spectra_core::choices::load(&e.state, "t");
        assert!(saved.sets.is_empty());
    }

    #[spectra_core::rt::test]
    async fn unknown_set_is_a_notice() {
        let mut e = env();
        e.img("a.jpg");
        let task = e.start(e.cfg(""));
        e.bus.publish(windows(&["DP-1"]));
        sets::apply_set(&e.bus, "mountains");
        let body = loop {
            if let Event::Notice { body, .. } = e.rx.recv().await.unwrap() {
                break body;
            }
        };
        assert!(body.contains("mountains"), "{body}");
        task.abort();
    }

    #[spectra_core::rt::test]
    async fn unchanged_set_follows_a_plugged_monitor_and_private_sets_skip_while_sharing() {
        use spectra_core::protocol::SetOp;
        let mut e = env();
        let a = e.img("a.jpg");
        let p = e.img("nsfw/p.jpg");
        let task = e.start(e.cfg(&format!(
            "private = [\"nsfw\"]\n[modes]\nsharing = {a:?}\n\
             [[sets]]\nname = \"A\"\npictures = {{ main = {a:?}, left-of-main = {a:?} }}\n\
             [[sets]]\nname = \"B\"\npictures = {{ main = {p:?} }}"
        )));
        e.bus.publish(windows(&["DP-1"]));
        e.bus.publish(Event::RolesChanged(Roles {
            main: Some("DP-1".into()),
            ..Default::default()
        }));
        e.bus.publish(sets_msg(SetOp::Apply, Some("A")));
        let l = list_where(&mut e.rx, |l| l.set.is_some()).await;
        assert!(l.sets.iter().find(|s| s.name == "B").unwrap().private);
        assert!(!l.sets.iter().find(|s| s.name == "A").unwrap().private);
        e.bus.publish(windows(&["DP-1", "DP-2"]));
        e.bus.publish(Event::RolesChanged(desk_roles()));
        let m = loop {
            let m = e.next_map().await;
            if m.get("DP-2").and_then(|v| v.path.as_deref()) == Some(a.as_str()) {
                break m;
            }
        };
        assert_eq!(path(&m, "DP-1"), Some(a.as_str()));
        // A share on: next, previous and random never pick B (A is all
        // that is left, so nothing changes).
        e.bus.publish(Event::ShareExposure(Exposure {
            held: true,
            all: true,
            monitors: Vec::new(),
        }));
        for op in [SetOp::Next, SetOp::Previous, SetOp::Random] {
            e.bus.publish(sets_msg(op, None));
        }
        sleep(Duration::from_millis(100)).await;
        let saved: Picks = spectra_core::choices::load(&e.state, "t");
        assert_eq!(saved.set.as_deref(), Some("A"));
        // Share over: next goes on to B.
        e.bus.publish(Event::ShareExposure(Exposure::default()));
        e.bus.publish(sets_msg(SetOp::Next, None));
        list_where(&mut e.rx, |l| l.set.as_ref().is_some_and(|s| s.name == "B")).await;
        task.abort();
    }

    // The list goes out at once with every thumbnail pending (""), then
    // again as they are made; a broken picture ends without one.
    #[spectra_core::rt::test]
    async fn thumbnails_fill_in() {
        let mut e = env();
        let a = e.img("a.png");
        image::RgbImage::from_pixel(32, 18, image::Rgb([1, 2, 3]))
            .save(&a)
            .unwrap();
        e.img("broken.jpg");
        let thumbs = e.dir.path().join("thumbs");
        let task = spectra_core::rt::spawn(run(
            e.bus.clone(),
            e.cfg(""),
            e.state.clone(),
            Some(thumbs.clone()),
        ));
        let first = list_where(&mut e.rx, |_| true).await;
        assert!(first.items.iter().all(|i| i.thumb.as_deref() == Some("")));
        let done = list_where(&mut e.rx, |l| {
            l.items.iter().all(|i| i.thumb.as_deref() != Some(""))
        })
        .await;
        let t = done.items[0].thumb.as_deref().unwrap();
        assert!(t.starts_with(thumbs.to_str().unwrap()) && Path::new(t).is_file());
        assert_eq!(done.items[1].thumb, None);
        task.abort();
        // `thumbnails = false`: no cache, no thumb field.
        let task = spectra_core::rt::spawn(run(
            e.bus.clone(),
            e.cfg("thumbnails = false"),
            e.state.clone(),
            Some(thumbs),
        ));
        let l = list_where(&mut e.rx, |_| true).await;
        assert!(l.items.iter().all(|i| i.thumb.is_none()));
        task.abort();
    }
}

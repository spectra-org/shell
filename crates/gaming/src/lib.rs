pub mod feature;
pub use feature::GamingFeature;

pub mod desktop;
mod detect;
mod marks;
pub mod procs;
pub mod session;
pub mod settings;
pub mod steam;

pub use detect::{Config, Detector, Rules, game_on_screen, windows};
pub use marks::Marks;

use std::path::PathBuf;
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Game, GameQuery, GameReply, GameSeen, GamingInfo, Snapshot};
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::time::Instant;

/// How often, at most, the desktop directories are checked for changes
/// (on the next window change or request).
const DESKTOP_CHECK: Duration = Duration::from_secs(5);

/// Publishes `GameChanged` when the game on screen differs from the last
/// result, and answers `GameQuery` with `GameReply`. Marks live in
/// `marks_path` (`games.json`). An invalid pattern in `cfg` surfaces as `Err`
/// from the future.
pub fn run(
    bus: Bus,
    cfg: Config,
    marks_path: Option<PathBuf>,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    run_with(bus, cfg, marks_path, desktop::system_dirs(), "/proc".into())
}

fn run_with(
    bus: Bus,
    cfg: Config,
    marks_path: Option<PathBuf>,
    dirs: Vec<PathBuf>,
    proc_root: PathBuf,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let rules = Rules::new(&cfg);
    let mut rx = bus.subscribe();
    let info = GamingInfo {
        dock: cfg.dock.as_str().into(),
        overlay: cfg.overlay.place.as_str().into(),
        strip_edge: cfg.overlay.strip_edge.as_str().into(),
        voice: cfg.mixer.voice.clone(),
    };
    let grace = Duration::from_secs(cfg.session_grace_s);
    async move {
        bus.publish(Event::slice(info));
        let mut d = Detector {
            rules: rules?,
            marks: Marks::load(marks_path),
            desktop: desktop::Watched::new(dirs, DESKTOP_CHECK),
            procs: procs::Procs::new(proc_root.clone()),
        };
        let mut g = Live {
            bus: bus.clone(),
            snap: Snapshot {
                monitors: vec![],
                windows: vec![],
            },
            last: None,
            session: session::Tracker::new(grace),
            proc_root,
        };
        loop {
            let deadline = g.session.deadline(Instant::now());
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::WindowsChanged(s)) => {
                        g.snap = s;
                        d.forget_gone(&g.snap);
                        d.desktop.refresh();
                        g.update(&mut d);
                    }
                    Ok(Event::GameQuery { id, query }) => {
                        d.desktop.refresh();
                        let mut reply = answer(query, &g.snap, &mut d);
                        // Marks may change what is on screen; a status answer
                        // is filled in after that.
                        g.update(&mut d);
                        if let GameReply::Status(s) = &mut reply {
                            s.clone_from(&g.last);
                        }
                        let reply = Arc::new(reply);
                        bus.publish(Event::GameReply { id, reply });
                    }
                    Ok(_) => {}
                    Err(RecvError::Lagged(n)) => {
                        eprintln!("gaming: bus lagged, skipped {n} events");
                    }
                    Err(RecvError::Closed) => return Ok(()),
                },
                _ = wait(deadline) => g.check(),
            }
        }
    }
}

/// Never resolves without a deadline.
async fn wait(deadline: Option<Instant>) {
    match deadline {
        Some(at) => spectra_core::rt::time::sleep_until(at).await,
        None => std::future::pending().await,
    }
}

/// What the loop keeps between events: the windows, the game on screen and
/// the session.
struct Live {
    bus: Bus,
    snap: Snapshot,
    last: Option<GameSeen>,
    session: session::Tracker,
    proc_root: PathBuf,
}

impl Live {
    fn update(&mut self, d: &mut Detector) {
        let seen = game_on_screen(&self.snap, d);
        let game = |s: &Option<GameSeen>| {
            s.as_ref().map(|g| Game {
                class: g.class.clone(),
                monitor: g.monitor.clone(),
            })
        };
        let changed = game(&seen) != game(&self.last);
        self.last = seen;
        // The session first: a module reacting to the game sees it already.
        let root = &self.proc_root;
        if self.session.update(
            self.last.as_ref(),
            &self.snap,
            Instant::now(),
            unix_now(),
            |pid| alive(root, pid),
        ) {
            self.publish_session();
        }
        if changed {
            self.bus.publish(Event::GameChanged(game(&self.last)));
        }
    }

    fn check(&mut self) {
        let root = &self.proc_root;
        if self
            .session
            .check(&self.snap, Instant::now(), |pid| alive(root, pid))
        {
            self.publish_session();
        }
    }

    fn publish_session(&self) {
        self.bus
            .publish(Event::GameSessionChanged(self.session.session()));
    }
}

fn alive(proc_root: &std::path::Path, pid: i32) -> bool {
    pid > 0 && proc_root.join(pid.to_string()).exists()
}

fn unix_now() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_secs())
}

fn answer(q: GameQuery, snap: &Snapshot, d: &mut Detector) -> GameReply {
    match q {
        GameQuery::Windows => GameReply::Windows(windows(snap, d)),
        GameQuery::Marks => GameReply::Marks(d.marks.data.clone()),
        GameQuery::Status => GameReply::Status(None),
        GameQuery::Why(class) => {
            let w = snap.windows.iter().find(|w| w.class == class);
            GameReply::Why(d.explain(&class, w))
        }
        GameQuery::Mark(c) => {
            d.marks.mark(&c);
            GameReply::Marks(d.marks.data.clone())
        }
        GameQuery::Unmark(c) => {
            d.marks.unmark(&c);
            GameReply::Marks(d.marks.data.clone())
        }
        GameQuery::Reset(c) => {
            d.marks.reset(&c);
            GameReply::Marks(d.marks.data.clone())
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{GameMarks, GameWhy, Monitor, Window};
    use spectra_core::rt::time::timeout;

    fn snap(class: &str) -> Snapshot {
        Snapshot {
            monitors: vec![Monitor {
                name: "DP-1".into(),
                x: 0,
                width: 3440,
                height: 1440,
                active_ws: 1,
                special_ws: None,
                description: String::new(),
                ..Default::default()
            }],
            windows: vec![Window {
                class: class.into(),
                pid: 0,
                content_type: "none".into(),
                workspace: 1,
                monitor: "DP-1".into(),
                hidden: false,
                ..Default::default()
            }],
        }
    }

    fn test_run(
        bus: Bus,
        cfg: Config,
        marks: Option<PathBuf>,
    ) -> impl std::future::Future<Output = anyhow::Result<()>> {
        let empty = std::env::temp_dir().join("spectra-gaming-test-none");
        run_with(bus, cfg, marks, vec![], empty)
    }

    async fn games(
        rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>,
    ) -> Vec<Option<Game>> {
        let mut games = Vec::new();
        let _ = timeout(Duration::from_millis(300), async {
            loop {
                if let Event::GameChanged(g) = rx.recv().await.unwrap() {
                    games.push(g);
                }
            }
        })
        .await;
        games
    }

    async fn ask(
        bus: &Bus,
        rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>,
        id: u64,
        query: GameQuery,
    ) -> GameReply {
        bus.publish(Event::GameQuery { id, query });
        timeout(Duration::from_secs(2), async {
            loop {
                if let Ok(Event::GameReply { id: got, reply }) = rx.recv().await
                    && got == id
                {
                    return (*reply).clone();
                }
            }
        })
        .await
        .expect("reply")
    }

    #[spectra_core::rt::test]
    async fn run_publishes_game_once() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(test_run(bus.clone(), Config::default(), None));
        bus.publish(Event::WindowsChanged(snap("steam_app_570")));
        bus.publish(Event::WindowsChanged(snap("steam_app_570")));
        assert_eq!(
            games(&mut rx).await,
            vec![Some(Game {
                class: "steam_app_570".into(),
                monitor: "DP-1".into()
            })]
        );
    }

    async fn next_session(
        rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>,
    ) -> Option<spectra_core::model::GameSession> {
        loop {
            if let Event::GameSessionChanged(s) = rx.recv().await.unwrap() {
                return s;
            }
        }
    }

    #[spectra_core::rt::test(paused)]
    async fn session_survives_leaving_screen_until_grace() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(test_run(bus.clone(), Config::default(), None));
        bus.publish(Event::WindowsChanged(snap("steam_app_570")));
        let s = next_session(&mut rx).await.unwrap();
        assert_eq!((s.class.as_str(), s.away_since), ("steam_app_570", None));
        // Another workspace: the game leaves the screen, the session stays.
        let mut away = snap("steam_app_570");
        away.monitors[0].active_ws = 2;
        bus.publish(Event::WindowsChanged(away.clone()));
        let a = next_session(&mut rx).await.unwrap();
        assert!(a.away_since.is_some());
        assert_eq!(a.started, s.started);
        // Back after four minutes: resumed, same start.
        spectra_core::rt::time::sleep(Duration::from_secs(240)).await;
        bus.publish(Event::WindowsChanged(snap("steam_app_570")));
        let b = next_session(&mut rx).await.unwrap();
        assert_eq!((b.started, b.away_since), (s.started, None));
        // Away again for the whole grace: it ends.
        bus.publish(Event::WindowsChanged(away));
        assert!(next_session(&mut rx).await.is_some());
        let ended = timeout(Duration::from_secs(301), next_session(&mut rx))
            .await
            .unwrap();
        assert_eq!(ended, None);
    }

    #[spectra_core::rt::test(paused)]
    async fn session_ends_when_game_closes() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(test_run(bus.clone(), Config::default(), None));
        bus.publish(Event::WindowsChanged(snap("steam_app_570")));
        assert!(next_session(&mut rx).await.is_some());
        let mut closed = snap("x");
        closed.windows.clear();
        bus.publish(Event::WindowsChanged(closed));
        assert_eq!(next_session(&mut rx).await, None);
    }

    #[spectra_core::rt::test]
    async fn run_publishes_dock_setting() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let cfg: Config = serde_json::from_str(r#"{"dock": "stack"}"#).unwrap();
        spectra_core::rt::spawn(test_run(bus.clone(), cfg, None));
        let got = timeout(Duration::from_secs(2), async {
            loop {
                if let Ok(e) = rx.recv().await
                    && let Some(g) = e.part::<GamingInfo>()
                {
                    return g.clone();
                }
            }
        })
        .await
        .unwrap();
        assert_eq!(got.dock, "stack");
        assert!(serde_json::from_str::<Config>(r#"{"dock": "hide"}"#).is_err());
        assert_eq!(Config::default().dock.as_str(), "replace");
    }

    #[spectra_core::rt::test]
    async fn marks_change_game_and_persist() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("games.json");
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(test_run(bus.clone(), Config::default(), Some(path.clone())));
        bus.publish(Event::WindowsChanged(snap("vintagestory-x")));
        let r = ask(
            &bus,
            &mut rx,
            7,
            GameQuery::Mark(vec!["vintagestory-x".into()]),
        )
        .await;
        assert_eq!(
            r,
            GameReply::Marks(GameMarks {
                marked: vec!["vintagestory-x".into()],
                unmarked: vec![]
            })
        );
        match ask(&bus, &mut rx, 8, GameQuery::Status).await {
            GameReply::Status(Some(s)) => assert_eq!(s.why, GameWhy::Mark),
            r => panic!("{r:?}"),
        }
        match ask(&bus, &mut rx, 9, GameQuery::Windows).await {
            GameReply::Windows(w) => assert!(w.windows[0].on_screen),
            r => panic!("{r:?}"),
        }
        ask(
            &bus,
            &mut rx,
            10,
            GameQuery::Reset(vec!["vintagestory-x".into()]),
        )
        .await;
        assert_eq!(
            ask(&bus, &mut rx, 11, GameQuery::Status).await,
            GameReply::Status(None)
        );
        assert!(
            std::fs::read_to_string(path)
                .unwrap()
                .contains("\"marked\": []")
        );
    }

    #[spectra_core::rt::test]
    async fn why_for_class_not_running() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(test_run(bus.clone(), Config::default(), None));
        match ask(&bus, &mut rx, 1, GameQuery::Why("steam".into())).await {
            GameReply::Why(x) => {
                assert!(!x.running && !x.game);
                assert_eq!(x.why, GameWhy::NotGames);
            }
            r => panic!("{r:?}"),
        }
    }

    #[spectra_core::rt::test]
    async fn run_rejects_bad_pattern() {
        let cfg = Config {
            games: vec!["(".into()],
            ..Config::default()
        };
        assert!(run(Bus::new(), cfg, None).await.is_err());
    }
}

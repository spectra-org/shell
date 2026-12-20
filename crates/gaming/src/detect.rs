use crate::desktop::Watched;
use crate::marks::Marks;
use crate::procs::{Ancestry, Procs};
use regex::Regex;
use serde::Deserialize;
use spectra_core::model::{
    GameExplain, GameSeen, GameStep, GameWhy, GameWindow, GameWindows, GamingDock, Snapshot, Window,
};
use std::collections::HashSet;

/// `[gaming]`: what counts as a game and the game session.
#[derive(Clone, Debug, PartialEq, Deserialize, schemars::JsonSchema)]
#[serde(default)]
pub struct Config {
    /// Class patterns that are games.
    pub games: Vec<String>,
    /// Class patterns that are never games unless marked.
    pub not_games: Vec<String>,
    /// Process names: a window whose process or a parent is one is a game.
    pub launchers: Vec<String>,
    /// A dock on the stats panel's edge: slide out for it, or stay beside it.
    pub dock: GamingDock,
    /// Seconds a game session outlives the game leaving the screen;
    /// 0 ends it at once. 0-86400.
    #[schemars(range(min = 0, max = 86400))]
    pub session_grace_s: u64,
    /// `[gaming.overlay]`, `[gaming.clips]`, `[gaming.mixer]`.
    pub overlay: crate::settings::Overlay,
    pub clips: crate::settings::Clips,
    pub mixer: crate::settings::Mixer,
}

fn strings(v: &[&str]) -> Vec<String> {
    v.iter().map(|s| s.to_string()).collect()
}

impl Default for Config {
    fn default() -> Self {
        Config {
            games: strings(&["^steam_app_\\d+$", "^gamescope$"]),
            not_games: strings(&[
                "(?i)^steam$",
                "(?i)^heroic$",
                "(?i)lutris",
                "(?i)prismlauncher",
                "(?i)^itch$",
                "(?i)bottles",
                "(?i)minigalaxy",
            ]),
            launchers: strings(&[
                "gamescope",
                "wine",
                "wine64",
                "wine-preloader",
                "wine64-preloader",
                "proton",
                "heroic",
                "lutris",
                "legendary",
                "umu-run",
            ]),
            dock: GamingDock::Replace,
            session_grace_s: 300,
            overlay: Default::default(),
            clips: Default::default(),
            mixer: Default::default(),
        }
    }
}

impl Config {
    /// The patterns compile and the ranges hold: a bad pattern is a config
    /// error at load, never a failed task at start.
    pub fn validate(&self) -> anyhow::Result<()> {
        compile("games", &self.games).map_err(|e| anyhow::anyhow!("gaming: {e}"))?;
        compile("not_games", &self.not_games).map_err(|e| anyhow::anyhow!("gaming: {e}"))?;
        if self.session_grace_s > 86_400 {
            anyhow::bail!(
                "gaming: session_grace_s = {} must be 0-86400",
                self.session_grace_s
            );
        }
        crate::settings::validate(&self.overlay, &self.clips, &self.mixer)
    }
}

fn compile(what: &str, patterns: &[String]) -> anyhow::Result<Vec<Regex>> {
    patterns
        .iter()
        .map(|p| Regex::new(p).map_err(|e| anyhow::anyhow!("invalid {what} pattern {p:?}: {e}")))
        .collect()
}

/// The compiled configuration.
pub struct Rules {
    games: Vec<Regex>,
    not_games: Vec<Regex>,
    launchers: Vec<String>,
}

impl Rules {
    pub fn new(cfg: &Config) -> anyhow::Result<Rules> {
        Ok(Rules {
            games: compile("game", &cfg.games)?,
            not_games: compile("not_games", &cfg.not_games)?,
            launchers: cfg.launchers.clone(),
        })
    }
}

/// Everything needed to decide whether a window is a game.
pub struct Detector {
    pub rules: Rules,
    pub marks: Marks,
    pub desktop: Watched,
    pub procs: Procs,
}

fn step(rule: GameWhy, hit: Option<bool>, detail: impl Into<String>) -> GameStep {
    GameStep {
        rule,
        hit,
        detail: detail.into(),
    }
}

impl Detector {
    /// Every rule for `class`, in order of precedence; `w` is a window of
    /// that class if one is open (needed for the process rules).
    pub fn explain(&mut self, class: &str, w: Option<&Window>) -> GameExplain {
        let mut steps = vec![
            step(GameWhy::Unmark, Some(self.marks.is_unmarked(class)), ""),
            step(GameWhy::Mark, Some(self.marks.is_marked(class)), ""),
        ];
        let ng = self.rules.not_games.iter().find(|r| r.is_match(class));
        steps.push(step(
            GameWhy::NotGames,
            Some(ng.is_some()),
            ng.map(|r| r.as_str()).unwrap_or_default(),
        ));
        let ancestry = w.map(|w| self.procs.ancestry(w.pid, &self.rules.launchers));
        steps.push(match w {
            Some(w) => step(
                GameWhy::ContentType,
                Some(w.content_type == "game"),
                w.content_type.as_str(),
            ),
            None => step(GameWhy::ContentType, None, "not running"),
        });
        steps.push(match w {
            Some(w) if self.procs.steam.is_steam(w.pid) => {
                step(GameWhy::Steam, Some(true), "its process")
            }
            Some(_) if ancestry == Some(Ancestry::Steam) => {
                step(GameWhy::Steam, Some(true), "a parent process")
            }
            Some(_) => step(GameWhy::Steam, Some(false), ""),
            None => step(GameWhy::Steam, None, "not running"),
        });
        let pat = self.rules.games.iter().find(|r| r.is_match(class));
        steps.push(step(
            GameWhy::Pattern,
            Some(pat.is_some()),
            pat.map(|r| r.as_str()).unwrap_or_default(),
        ));
        let names = w.map(|w| self.procs.names(w.pid)).unwrap_or_default();
        steps.push(match self.desktop.index.lookup(class, &names) {
            Some(e) if e.game => step(
                GameWhy::Desktop,
                Some(true),
                format!("{}.desktop: Categories has Game", e.id),
            ),
            Some(e) => step(
                GameWhy::Desktop,
                Some(false),
                format!("{}.desktop: no Game category", e.id),
            ),
            None => step(GameWhy::Desktop, Some(false), "no desktop file"),
        });
        steps.push(match ancestry {
            Some(Ancestry::Launcher(l)) => step(GameWhy::Launcher, Some(true), l),
            Some(_) => step(GameWhy::Launcher, Some(false), ""),
            None => step(GameWhy::Launcher, None, "not running"),
        });
        let why = steps
            .iter()
            .find(|s| s.hit == Some(true))
            .map_or(GameWhy::None, |s| s.rule);
        GameExplain {
            class: class.into(),
            running: w.is_some(),
            game: why.says_game(),
            why,
            steps,
        }
    }

    pub fn classify(&mut self, w: &Window) -> (bool, GameWhy) {
        let e = self.explain(&w.class, Some(w));
        (e.game, e.why)
    }

    /// The desktop file's name, else the class.
    pub fn app_name(&mut self, w: &Window) -> String {
        let names = self.procs.names(w.pid);
        self.desktop
            .index
            .lookup(&w.class, &names)
            .map_or_else(|| w.class.clone(), |e| e.name.clone())
    }

    /// Drops cached process data of pids that no longer have a window.
    pub fn forget_gone(&mut self, s: &Snapshot) {
        let live: HashSet<i32> = s.windows.iter().map(|w| w.pid).collect();
        self.procs.retain(&live);
    }
}

/// The window game mode sees: a game that is not hidden and sits on its
/// monitor's active or special workspace. Focus is deliberately ignored
/// (008). With several, the largest monitor wins, then the first in window
/// order. Returns its index and why it is a game.
fn pick(s: &Snapshot, d: &mut Detector) -> Option<(usize, GameWhy)> {
    let mut best: Option<(i64, usize, GameWhy)> = None;
    for (i, w) in s.windows.iter().enumerate() {
        if w.hidden {
            continue;
        }
        let Some(mon) = s.monitors.iter().find(|mon| mon.name == w.monitor) else {
            continue;
        };
        if w.workspace != mon.active_ws && Some(w.workspace) != mon.special_ws {
            continue;
        }
        let (game, why) = d.classify(w);
        if !game {
            continue;
        }
        let area = i64::from(mon.width) * i64::from(mon.height);
        if best.as_ref().is_none_or(|(a, _, _)| area > *a) {
            best = Some((area, i, why));
        }
    }
    best.map(|(_, i, why)| (i, why))
}

pub fn game_on_screen(s: &Snapshot, d: &mut Detector) -> Option<GameSeen> {
    pick(s, d).map(|(i, why)| GameSeen {
        class: s.windows[i].class.clone(),
        monitor: s.windows[i].monitor.clone(),
        why,
    })
}

/// Every open window, numbered from 1 in snapshot order.
pub fn windows(s: &Snapshot, d: &mut Detector) -> GameWindows {
    let seen = pick(s, d);
    let windows = s
        .windows
        .iter()
        .enumerate()
        .map(|(i, w)| {
            let (game, why) = d.classify(w);
            GameWindow {
                number: u32::try_from(i + 1).unwrap_or(u32::MAX),
                app: d.app_name(w),
                class: w.class.clone(),
                monitor: w.monitor.clone(),
                game,
                why,
                on_screen: seen.is_some_and(|(j, _)| j == i),
            }
        })
        .collect();
    GameWindows {
        windows,
        game: seen.map(|(i, why)| GameSeen {
            class: s.windows[i].class.clone(),
            monitor: s.windows[i].monitor.clone(),
            why,
        }),
    }
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;
    use crate::desktop::{Entry, Index};
    use spectra_core::model::Monitor;
    use std::fs;
    use std::time::Duration;

    pub(crate) struct Env {
        pub dir: tempfile::TempDir,
        pub d: Detector,
    }

    pub(crate) fn env_with(entries: Vec<Entry>) -> Env {
        let dir = tempfile::tempdir().unwrap();
        let procs = dir.path().join("proc");
        fs::create_dir(&procs).unwrap();
        let mut desktop = Watched::new(vec![], Duration::from_secs(3600));
        desktop.index = Index::build(entries);
        let d = Detector {
            rules: Rules::new(&Config::default()).unwrap(),
            marks: Marks::load(Some(dir.path().join("games.json"))),
            desktop,
            procs: Procs::new(procs),
        };
        Env { dir, d }
    }

    pub(crate) fn env() -> Env {
        env_with(vec![])
    }

    impl Env {
        fn proc(&self, pid: i32, ppid: i32, comm: &str, environ: &[u8]) {
            let p = self.dir.path().join("proc").join(pid.to_string());
            fs::create_dir_all(&p).unwrap();
            fs::write(p.join("environ"), environ).unwrap();
            fs::write(p.join("comm"), format!("{comm}\n")).unwrap();
            fs::write(p.join("stat"), format!("{pid} ({comm}) S {ppid} 0")).unwrap();
        }
    }

    fn game_entry(id: &str, wm: Option<&str>, exec: Option<&str>, game: bool) -> Entry {
        Entry {
            id: id.into(),
            name: format!("{id} app"),
            game,
            wm_class: wm.map(Into::into),
            exec: exec.map(Into::into),
        }
    }

    fn mon(name: &str, width: i32) -> Monitor {
        Monitor {
            name: name.into(),
            x: 0,
            width,
            height: 1440,
            active_ws: 1,
            special_ws: Some(-98),
            description: String::new(),
            ..Default::default()
        }
    }

    pub(crate) fn win(class: &str, monitor: &str, workspace: i64) -> Window {
        Window {
            class: class.into(),
            pid: 1,
            content_type: "none".into(),
            workspace,
            monitor: monitor.into(),
            hidden: false,
            ..Default::default()
        }
    }

    fn snap(monitors: Vec<Monitor>, windows: Vec<Window>) -> Snapshot {
        Snapshot { monitors, windows }
    }

    fn dp1(ws: i64) -> Snapshot {
        snap(
            vec![mon("DP-1", 3440)],
            vec![win("steam_app_570", "DP-1", ws)],
        )
    }

    fn seen(class: &str, monitor: &str, why: GameWhy) -> Option<GameSeen> {
        Some(GameSeen {
            class: class.into(),
            monitor: monitor.into(),
            why,
        })
    }

    fn why(e: &mut Env, w: &Window) -> (bool, GameWhy) {
        e.d.classify(w)
    }

    #[test]
    fn steam_class_is_game() {
        let mut e = env();
        assert_eq!(
            why(&mut e, &win("steam_app_570", "DP-1", 1)),
            (true, GameWhy::Pattern)
        );
        assert_eq!(
            why(&mut e, &win("kitty", "DP-1", 1)),
            (false, GameWhy::None)
        );
    }

    #[test]
    fn content_type_game_is_game() {
        let mut w = win("foo", "DP-1", 1);
        w.content_type = "game".into();
        assert_eq!(why(&mut env(), &w), (true, GameWhy::ContentType));
    }

    #[test]
    fn game_on_active_ws_detected() {
        assert_eq!(
            game_on_screen(&dp1(1), &mut env().d),
            seen("steam_app_570", "DP-1", GameWhy::Pattern)
        );
    }

    #[test]
    fn game_on_other_ws_ignored() {
        assert_eq!(game_on_screen(&dp1(5), &mut env().d), None);
    }

    #[test]
    fn game_on_special_ws_detected() {
        assert!(game_on_screen(&dp1(-98), &mut env().d).is_some());
    }

    #[test]
    fn hidden_game_ignored() {
        let mut s = dp1(1);
        s.windows[0].hidden = true;
        assert_eq!(game_on_screen(&s, &mut env().d), None);
    }

    #[test]
    fn focus_elsewhere_still_detected() {
        let mut s = dp1(1);
        s.monitors.push(mon("DP-3", 2560));
        s.windows.push(win("kitty", "DP-3", 1));
        assert_eq!(game_on_screen(&s, &mut env().d).unwrap().monitor, "DP-1");
    }

    #[test]
    fn prefers_largest_monitor() {
        let s = snap(
            vec![mon("DP-3", 2560), mon("DP-1", 3440)],
            vec![win("steam_app_1", "DP-3", 1), win("steam_app_2", "DP-1", 1)],
        );
        assert_eq!(game_on_screen(&s, &mut env().d).unwrap().monitor, "DP-1");
    }

    #[test]
    fn steam_env_window_is_game() {
        let mut e = env();
        e.proc(123, 1, "SpaceEngineers2", b"SteamAppId=244850\0");
        let mut w = win("SpaceEngineers2.exe", "DP-1", 1);
        w.pid = 123;
        let s = snap(vec![mon("DP-1", 3440)], vec![w]);
        assert_eq!(
            game_on_screen(&s, &mut e.d),
            seen("SpaceEngineers2.exe", "DP-1", GameWhy::Steam)
        );
    }

    #[test]
    fn steam_client_is_not_game() {
        let mut e = env();
        e.proc(124, 1, "steam", b"HOME=/x\0");
        let mut w = win("steam", "DP-1", 1);
        w.pid = 124;
        assert_eq!(why(&mut e, &w), (false, GameWhy::NotGames));
    }

    #[test]
    fn steam_parent_is_game() {
        let mut e = env();
        e.proc(200, 150, "game", b"");
        e.proc(150, 1, "reaper", b"SteamGameId=9\0");
        let mut w = win("whatever", "DP-1", 1);
        w.pid = 200;
        assert_eq!(why(&mut e, &w), (true, GameWhy::Steam));
        let x = e.d.explain("whatever", Some(&w));
        assert_eq!(x.steps[4].detail, "a parent process");
    }

    #[test]
    fn launcher_parent_is_game() {
        let mut e = env();
        e.proc(300, 250, "Game.exe", b"");
        e.proc(250, 1, "umu-run", b"");
        let mut w = win("game.exe", "DP-1", 1);
        w.pid = 300;
        assert_eq!(why(&mut e, &w), (true, GameWhy::Launcher));
    }

    #[test]
    fn desktop_file_game_by_class_and_by_exec() {
        let mut e = env_with(vec![
            game_entry("vintagestory", None, Some("vintagestory"), true),
            game_entry("org.gnome.Nautilus", None, None, false),
        ]);
        assert_eq!(
            why(&mut e, &win("VintageStory", "DP-1", 1)),
            (true, GameWhy::Desktop)
        );
        e.proc(400, 1, "vintagestory", b"");
        let mut w = win("Vintagestory-Client", "DP-1", 1);
        w.pid = 400;
        assert_eq!(why(&mut e, &w), (true, GameWhy::Desktop));
        assert_eq!(e.d.app_name(&w), "vintagestory app");
        assert_eq!(
            why(&mut e, &win("org.gnome.Nautilus", "DP-1", 1)),
            (false, GameWhy::None)
        );
    }

    #[test]
    fn precedence_unmark_mark_not_games() {
        let mut e = env_with(vec![game_entry(
            "org.prismlauncher.PrismLauncher",
            None,
            None,
            true,
        )]);
        let prism = win("org.prismlauncher.PrismLauncher", "DP-1", 1);
        assert_eq!(why(&mut e, &prism), (false, GameWhy::NotGames));
        e.d.marks.mark(&["org.prismlauncher.PrismLauncher".into()]);
        assert_eq!(why(&mut e, &prism), (true, GameWhy::Mark));
        let app = win("steam_app_5", "DP-1", 1);
        e.d.marks.unmark(&["steam_app_5".into()]);
        assert_eq!(why(&mut e, &app), (false, GameWhy::Unmark));
        e.d.marks.mark(&["kitty".into()]);
        assert_eq!(why(&mut e, &win("kitty", "DP-1", 1)), (true, GameWhy::Mark));
    }

    #[test]
    fn explain_not_running_skips_process_rules() {
        let mut e = env_with(vec![game_entry("vintagestory", None, Some("vs"), true)]);
        let x = e.d.explain("vintagestory", None);
        assert!(!x.running);
        assert!(x.game);
        assert_eq!(x.why, GameWhy::Desktop);
        let rules: Vec<_> = x.steps.iter().map(|s| (s.rule, s.hit)).collect();
        assert_eq!(
            rules,
            vec![
                (GameWhy::Unmark, Some(false)),
                (GameWhy::Mark, Some(false)),
                (GameWhy::NotGames, Some(false)),
                (GameWhy::ContentType, None),
                (GameWhy::Steam, None),
                (GameWhy::Pattern, Some(false)),
                (GameWhy::Desktop, Some(true)),
                (GameWhy::Launcher, None),
            ]
        );
        assert_eq!(
            x.steps[6].detail,
            "vintagestory.desktop: Categories has Game"
        );
    }

    #[test]
    fn windows_list_numbers_and_marks_on_screen() {
        let mut e = env();
        let s = snap(
            vec![mon("DP-1", 3440)],
            vec![win("kitty", "DP-1", 1), win("steam_app_1", "DP-1", 1)],
        );
        let l = windows(&s, &mut e.d);
        assert_eq!(l.windows.len(), 2);
        assert_eq!(l.windows[0].number, 1);
        assert_eq!(l.windows[0].app, "kitty");
        assert!(!l.windows[0].game && !l.windows[0].on_screen);
        assert!(l.windows[1].game && l.windows[1].on_screen);
        assert_eq!(l.windows[1].why, GameWhy::Pattern);
        assert_eq!(l.game, seen("steam_app_1", "DP-1", GameWhy::Pattern));
    }

    #[test]
    fn bad_regex_errors() {
        let cfg = Config {
            games: vec!["(".into()],
            ..Config::default()
        };
        let e = Rules::new(&cfg).err().expect("should fail");
        assert!(e.to_string().contains('('));
        let cfg = Config {
            not_games: vec!["[".into()],
            ..Config::default()
        };
        assert!(Rules::new(&cfg).is_err());
    }

    /// A bad pattern is a config error at load (and `spectra config check`),
    /// not a failed task that stops the daemon.
    #[test]
    fn validate_catches_a_bad_pattern() {
        for cfg in [
            Config {
                games: vec!["(".into()],
                ..Config::default()
            },
            Config {
                not_games: vec!["[".into()],
                ..Config::default()
            },
        ] {
            let e = cfg.validate().expect_err("should fail");
            assert!(e.to_string().contains("pattern"), "{e}");
        }
        assert!(Config::default().validate().is_ok());
    }
}

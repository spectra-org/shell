//! The game session: starts when a game comes on screen, survives it
//! leaving the screen (minimized, another workspace, unfocused) for a grace
//! period, resumes when it is back, ends when its window and process are
//! gone or the grace ran out. Pure: time and process checks come in.

use std::time::Duration;

use spectra_core::model::{GameSeen, GameSession, Snapshot};
use spectra_core::rt::time::Instant;

/// How often an away session checks whether its process is gone.
pub const CHECK: Duration = Duration::from_secs(5);

struct Live {
    class: String,
    pid: i32,
    started: u64,
    /// When it left the screen: monotonic (for the grace) and wall (shown).
    away: Option<(Instant, u64)>,
}

pub struct Tracker {
    grace: Duration,
    live: Option<Live>,
}

impl Tracker {
    pub fn new(grace: Duration) -> Tracker {
        Tracker { grace, live: None }
    }

    pub fn session(&self) -> Option<GameSession> {
        self.live.as_ref().map(|l| GameSession {
            class: l.class.clone(),
            pid: l.pid,
            started: l.started,
            away_since: l.away.map(|(_, w)| w),
        })
    }

    /// When `check` should run next: while away, the end of the grace or
    /// the next process check, whichever is first.
    pub fn deadline(&self, now: Instant) -> Option<Instant> {
        let (at, _) = self.live.as_ref()?.away?;
        Some((at + self.grace).min(now + CHECK))
    }

    /// The game on screen changed (or the windows did). Returns true when
    /// the session changed.
    pub fn update(
        &mut self,
        seen: Option<&GameSeen>,
        snap: &Snapshot,
        now: Instant,
        wall: u64,
        alive: impl Fn(i32) -> bool,
    ) -> bool {
        let Some(g) = seen else {
            return self.leave(snap, now, wall, alive);
        };
        let pid = snap
            .windows
            .iter()
            .find(|w| w.class == g.class && w.monitor == g.monitor)
            .map_or(0, |w| w.pid);
        match &mut self.live {
            Some(l) if l.class == g.class => {
                let new_pid = pid > 0 && pid != l.pid;
                if new_pid {
                    l.pid = pid;
                }
                l.away.take().is_some() || new_pid
            }
            _ => {
                self.live = Some(Live {
                    class: g.class.clone(),
                    pid,
                    started: wall,
                    away: None,
                });
                true
            }
        }
    }

    /// The timer from `deadline` fired. Returns true when the session ended.
    pub fn check(&mut self, snap: &Snapshot, now: Instant, alive: impl Fn(i32) -> bool) -> bool {
        let Some(l) = &self.live else {
            return false;
        };
        let Some((at, _)) = l.away else {
            return false;
        };
        if now.saturating_duration_since(at) >= self.grace || gone(l, snap, &alive) {
            self.live = None;
            return true;
        }
        false
    }

    fn leave(
        &mut self,
        snap: &Snapshot,
        now: Instant,
        wall: u64,
        alive: impl Fn(i32) -> bool,
    ) -> bool {
        let Some(l) = &mut self.live else {
            return false;
        };
        if self.grace.is_zero() || gone(l, snap, &alive) {
            self.live = None;
            return true;
        }
        if l.away.is_some() {
            return false;
        }
        l.away = Some((now, wall));
        true
    }
}

/// No window of the game left and its process ended (a window that is only
/// re-created, e.g. on a resolution change, keeps the session).
fn gone(l: &Live, snap: &Snapshot, alive: &impl Fn(i32) -> bool) -> bool {
    !snap.windows.iter().any(|w| w.class == l.class) && !(l.pid > 0 && alive(l.pid))
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{GameWhy, Window};

    fn seen(class: &str) -> GameSeen {
        GameSeen {
            class: class.into(),
            monitor: "DP-1".into(),
            why: GameWhy::Steam,
        }
    }

    fn snap(classes: &[&str]) -> Snapshot {
        Snapshot {
            monitors: vec![],
            windows: classes
                .iter()
                .map(|c| Window {
                    class: (*c).into(),
                    pid: 42,
                    content_type: "none".into(),
                    workspace: 1,
                    monitor: "DP-1".into(),
                    hidden: false,
                    ..Default::default()
                })
                .collect(),
        }
    }

    const GRACE: Duration = Duration::from_secs(300);

    #[test]
    fn starts_leaves_and_resumes_with_same_start() {
        let t0 = Instant::now();
        let mut t = Tracker::new(GRACE);
        let game = snap(&["steam_app_1"]);
        assert!(t.update(Some(&seen("steam_app_1")), &game, t0, 1000, |_| true));
        assert_eq!(t.session().unwrap().started, 1000);
        // Minimized / another workspace: the window is still there.
        assert!(t.update(None, &game, t0 + Duration::from_secs(10), 1010, |_| true));
        assert_eq!(t.session().unwrap().away_since, Some(1010));
        // Back within the grace: same session, start kept.
        let back = t0 + Duration::from_secs(200);
        assert!(t.update(Some(&seen("steam_app_1")), &game, back, 1200, |_| true));
        let s = t.session().unwrap();
        assert_eq!((s.started, s.away_since), (1000, None));
        // On screen again, nothing changes.
        assert!(!t.update(Some(&seen("steam_app_1")), &game, back, 1201, |_| true));
    }

    #[test]
    fn grace_runs_out() {
        let t0 = Instant::now();
        let mut t = Tracker::new(GRACE);
        let game = snap(&["steam_app_1"]);
        t.update(Some(&seen("steam_app_1")), &game, t0, 1000, |_| true);
        t.update(None, &game, t0, 1000, |_| true);
        assert_eq!(t.deadline(t0), Some(t0 + CHECK));
        assert_eq!(t.deadline(t0 + Duration::from_secs(298)), Some(t0 + GRACE));
        assert!(!t.check(&game, t0 + Duration::from_secs(299), |_| true));
        assert!(t.check(&game, t0 + GRACE, |_| true));
        assert_eq!(t.session(), None);
        assert_eq!(t.deadline(t0), None);
    }

    #[test]
    fn ends_when_window_and_process_are_gone() {
        let t0 = Instant::now();
        let mut t = Tracker::new(GRACE);
        t.update(
            Some(&seen("steam_app_1")),
            &snap(&["steam_app_1"]),
            t0,
            1,
            |_| true,
        );
        // Closed: no window, process dead.
        assert!(t.update(None, &snap(&[]), t0, 2, |_| false));
        assert_eq!(t.session(), None);
    }

    #[test]
    fn window_recreated_with_process_alive_keeps_session() {
        let t0 = Instant::now();
        let mut t = Tracker::new(GRACE);
        t.update(
            Some(&seen("steam_app_1")),
            &snap(&["steam_app_1"]),
            t0,
            1,
            |_| true,
        );
        assert!(t.update(None, &snap(&[]), t0, 2, |p| p == 42));
        assert!(t.session().is_some());
        // The process exits while away: the next check ends it.
        assert!(t.check(&snap(&[]), t0 + CHECK, |_| false));
    }

    #[test]
    fn another_game_starts_a_new_session() {
        let t0 = Instant::now();
        let mut t = Tracker::new(GRACE);
        let both = snap(&["steam_app_1", "steam_app_2"]);
        t.update(Some(&seen("steam_app_1")), &both, t0, 1, |_| true);
        t.update(None, &both, t0, 2, |_| true);
        assert!(t.update(Some(&seen("steam_app_2")), &both, t0, 3, |_| true));
        let s = t.session().unwrap();
        assert_eq!((s.class.as_str(), s.started), ("steam_app_2", 3));
    }

    #[test]
    fn zero_grace_ends_on_leave() {
        let t0 = Instant::now();
        let mut t = Tracker::new(Duration::ZERO);
        let game = snap(&["steam_app_1"]);
        t.update(Some(&seen("steam_app_1")), &game, t0, 1, |_| true);
        assert!(t.update(None, &game, t0, 2, |_| true));
        assert_eq!(t.session(), None);
    }
}

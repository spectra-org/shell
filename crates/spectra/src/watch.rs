//! Config file watching: a poll of the file's identity every
//! `interval`, so no inotify dependency. Each poll re-resolves symlinks (a Nix
//! store link that home-manager re-points) and reads the target's inode, size
//! and times (an editor that writes a new file and renames it over the old).
//! A change fires once the file has stayed the same for `quiet`.

use std::os::unix::fs::MetadataExt;
use std::path::{Path, PathBuf};
use std::time::Duration;

use spectra_core::rt::sync::{mpsc, watch};
use spectra_core::rt::time::{Instant, Interval, MissedTickBehavior};

/// Poll interval for the config file.
pub const INTERVAL: Duration = Duration::from_millis(500);
/// Debounce: how long the file must stay unchanged before a reload.
pub const QUIET: Duration = Duration::from_millis(300);
/// Battery mode (166): the polls run this many times slower (a config
/// edit takes up to 2 s instead of 0.5 s to apply).
pub const BATTERY_FACTOR: u32 = 4;

/// What identifies one version of the file. `None` (from `stamp`) = missing.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Stamp {
    target: PathBuf,
    dev: u64,
    ino: u64,
    len: u64,
    mtime: (i64, i64),
    ctime: (i64, i64),
}

/// The file's identity now, following every symlink; `None` if it (or a link
/// target) is missing or unreadable.
pub fn stamp(path: &Path) -> Option<Stamp> {
    let target = std::fs::canonicalize(path).ok()?;
    let m = std::fs::metadata(&target).ok()?;
    Some(Stamp {
        target,
        dev: m.dev(),
        ino: m.ino(),
        len: m.len(),
        mtime: (m.mtime(), m.mtime_nsec()),
        ctime: (m.ctime(), m.ctime_nsec()),
    })
}

/// Fires once per burst of changes, `quiet` after the last one was seen.
pub struct Debounce<T = Option<Stamp>> {
    last: T,
    since: Option<Instant>,
    quiet: Duration,
}

impl<T: PartialEq> Debounce<T> {
    /// `initial`: the stamp of the file already loaded (no reload for it).
    pub fn new(initial: T, quiet: Duration) -> Self {
        Self {
            last: initial,
            since: None,
            quiet,
        }
    }

    /// Feeds one poll; true when a reload is due.
    pub fn observe(&mut self, now_stamp: T, now: Instant) -> bool {
        if now_stamp != self.last {
            self.last = now_stamp;
            self.since = Some(now);
            return false;
        }
        match self.since {
            Some(t) if now.duration_since(t) >= self.quiet => {
                self.since = None;
                true
            }
            _ => false,
        }
    }
}

/// Ticks every `interval`, [`BATTERY_FACTOR`] times slower while `slow`
/// holds (battery mode).
pub struct Ticker {
    tick: Interval,
    interval: Duration,
    slow: watch::Receiver<bool>,
}

impl Ticker {
    pub fn new(interval: Duration, slow: watch::Receiver<bool>) -> Ticker {
        let tick = Self::make(interval, *slow.borrow(), true);
        Ticker {
            tick,
            interval,
            slow,
        }
    }

    fn make(interval: Duration, slow: bool, now: bool) -> Interval {
        let every = if slow {
            interval * BATTERY_FACTOR
        } else {
            interval
        };
        let start = if now {
            Instant::now()
        } else {
            Instant::now() + every
        };
        let mut t = spectra_core::rt::time::interval_at(start, every);
        t.set_missed_tick_behavior(MissedTickBehavior::Delay);
        t
    }

    pub async fn tick(&mut self) {
        loop {
            spectra_core::select! {
                _ = self.tick.tick() => return,
                Ok(()) = self.slow.changed() => {
                    let slow = *self.slow.borrow_and_update();
                    self.tick = Self::make(self.interval, slow, false);
                }
            }
        }
    }
}

/// Polls `path` every `interval` (slower while `slow`) and sends `()` for
/// each settled change. Ends when the receiver is gone.
pub async fn poll(
    path: PathBuf,
    interval: Duration,
    quiet: Duration,
    slow: watch::Receiver<bool>,
    tx: mpsc::Sender<()>,
) {
    let mut d = Debounce::new(stamp(&path), quiet);
    let mut tick = Ticker::new(interval, slow);
    loop {
        tick.tick().await;
        if d.observe(stamp(&path), Instant::now()) && tx.send(()).await.is_err() {
            return;
        }
    }
}

/// Polls the user's `rules.d` folder (127) the same way: its files' names
/// and contents, small text files.
pub async fn poll_dir(
    dir: PathBuf,
    interval: Duration,
    quiet: Duration,
    slow: watch::Receiver<bool>,
    tx: mpsc::Sender<()>,
) {
    let mut d = Debounce::new(spectra_rules::user::fingerprint(&dir), quiet);
    let mut tick = Ticker::new(interval, slow);
    loop {
        tick.tick().await;
        let now = spectra_rules::user::fingerprint(&dir);
        if d.observe(now, Instant::now()) && tx.send(()).await.is_err() {
            return;
        }
    }
}

/// The user's `rules.d` beside `config`.
pub fn rules_dir(config: &Path) -> PathBuf {
    spectra_rules::user::dir(config)
}

/// What a reload compares: the config file and the `rules.d` folder.
pub fn snapshot(config: &Path) -> Option<String> {
    let text = std::fs::read_to_string(config).ok();
    let rules = spectra_rules::user::fingerprint(&spectra_rules::user::dir(config));
    match (text, rules.is_empty()) {
        (None, true) => None,
        (t, _) => Some(format!("{}\0{rules}", t.unwrap_or_default())),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn st(n: u64) -> Option<Stamp> {
        Some(Stamp {
            target: PathBuf::from("/c.toml"),
            dev: 1,
            ino: n,
            len: 1,
            mtime: (0, 0),
            ctime: (0, 0),
        })
    }

    #[test]
    fn unchanged_never_fires() {
        let t0 = Instant::now();
        let mut d = Debounce::new(st(1), QUIET);
        for i in 0..10 {
            assert!(!d.observe(st(1), t0 + INTERVAL * i));
        }
    }

    #[test]
    fn fires_once_after_quiet() {
        let t0 = Instant::now();
        let mut d = Debounce::new(st(1), QUIET);
        assert!(!d.observe(st(2), t0));
        assert!(!d.observe(st(2), t0 + Duration::from_millis(100)));
        assert!(d.observe(st(2), t0 + Duration::from_millis(300)));
        assert!(!d.observe(st(2), t0 + Duration::from_millis(800)));
    }

    #[test]
    fn each_change_restarts_the_wait() {
        let t0 = Instant::now();
        let ms = Duration::from_millis;
        let mut d = Debounce::new(st(1), QUIET);
        assert!(!d.observe(st(2), t0));
        assert!(!d.observe(st(3), t0 + ms(250)));
        assert!(!d.observe(st(3), t0 + ms(500)));
        assert!(d.observe(st(3), t0 + ms(550)));
    }

    #[test]
    fn missing_then_back_is_a_change() {
        // An editor that moves the old file away and writes a new one.
        let t0 = Instant::now();
        let ms = Duration::from_millis;
        let mut d = Debounce::new(st(1), QUIET);
        assert!(!d.observe(None, t0));
        assert!(!d.observe(st(2), t0 + ms(100)));
        assert!(d.observe(st(2), t0 + ms(400)));
    }

    #[test]
    fn stamp_sees_in_place_write() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "a = 1\n").unwrap();
        let a = stamp(&p);
        std::fs::write(&p, "a = 22\n").unwrap();
        assert!(a.is_some());
        assert_ne!(a, stamp(&p));
    }

    #[test]
    fn stamp_sees_replace_by_rename() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "a = 1\n").unwrap();
        let a = stamp(&p);
        // Same length, possibly the same mtime: only the inode tells.
        let tmp = dir.path().join(".c.toml.swp");
        std::fs::write(&tmp, "a = 2\n").unwrap();
        std::fs::rename(&tmp, &p).unwrap();
        assert_ne!(a, stamp(&p));
    }

    #[test]
    fn stamp_follows_a_repointed_symlink() {
        let dir = tempfile::tempdir().unwrap();
        let store = dir.path().join("store");
        std::fs::create_dir(&store).unwrap();
        let (one, two) = (store.join("one.toml"), store.join("two.toml"));
        std::fs::write(&one, "a = 1\n").unwrap();
        std::fs::write(&two, "a = 2\n").unwrap();
        let link = dir.path().join("config.toml");
        std::os::unix::fs::symlink(&one, &link).unwrap();
        let a = stamp(&link).unwrap();
        assert_eq!(a.target, std::fs::canonicalize(&one).unwrap());
        // home-manager style: a new link renamed over the old one.
        let tmp = dir.path().join("config.toml.tmp");
        std::os::unix::fs::symlink(&two, &tmp).unwrap();
        std::fs::rename(&tmp, &link).unwrap();
        let b = stamp(&link).unwrap();
        assert_eq!(b.target, std::fs::canonicalize(&two).unwrap());
        assert_ne!(a, b);
    }

    #[test]
    fn stamp_of_missing_or_dangling_is_none() {
        let dir = tempfile::tempdir().unwrap();
        assert_eq!(stamp(&dir.path().join("nope.toml")), None);
        let link = dir.path().join("l.toml");
        std::os::unix::fs::symlink(dir.path().join("gone"), &link).unwrap();
        assert_eq!(stamp(&link), None);
    }

    #[spectra_core::rt::test]
    async fn poll_signals_once_per_settled_change() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "a = 1\n").unwrap();
        let (tx, mut rx) = mpsc::channel(4);
        let ms = Duration::from_millis;
        let task =
            spectra_core::rt::spawn(poll(p.clone(), ms(20), ms(60), watch::channel(false).1, tx));
        spectra_core::rt::time::sleep(ms(100)).await;
        assert!(rx.try_recv().is_err(), "no change, no signal");
        let tmp = dir.path().join("c.tmp");
        std::fs::write(&tmp, "a = 2\n").unwrap();
        std::fs::rename(&tmp, &p).unwrap();
        spectra_core::rt::time::timeout(ms(1000), rx.recv())
            .await
            .expect("signal")
            .unwrap();
        spectra_core::rt::time::sleep(ms(200)).await;
        assert!(rx.try_recv().is_err(), "one signal per change");
        task.abort();
    }

    #[spectra_core::rt::test(paused)]
    async fn ticker_slows_down_in_battery_mode() {
        let (tx, rx) = watch::channel(false);
        let mut t = Ticker::new(Duration::from_millis(500), rx);
        let count = async |t: &mut Ticker| {
            let end = Instant::now() + Duration::from_secs(10);
            let mut n = 0;
            while Instant::now() < end {
                t.tick().await;
                n += 1;
            }
            n
        };
        // The first tick comes at once.
        assert_eq!(count(&mut t).await, 21);
        tx.send(true).unwrap();
        assert_eq!(count(&mut t).await, 5);
    }
}

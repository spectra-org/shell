//! Which MangoHud log is the game's. Every process MangoHud
//! is loaded into writes its own log (a launcher and its game, or every
//! Vulkan app with MangoHud on for the whole session), so "the newest file"
//! is not enough. MangoHud keeps its log open while it writes, so the log
//! the game's process holds open is the game's: `/proc/<pid>/fd` links,
//! compared with the log folder only (nothing else of the process is kept).
//! Without that (no pid, or the game's window belongs to another process
//! than the one MangoHud runs in): the log being written, the newest first,
//! kept while it is still written.

use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime};

/// A log written within this long is still live.
const LIVE: Duration = Duration::from_secs(2);

pub fn is_log(p: &Path) -> bool {
    p.extension().is_some_and(|e| e == "csv")
        && !p
            .file_name()
            .is_some_and(|n| n.to_string_lossy().ends_with("_summary.csv"))
}

/// The log in `dir` that process `pid` holds open, if any.
pub fn held(proc_root: &Path, pid: u32, dir: &Path) -> Option<PathBuf> {
    let canon = std::fs::canonicalize(dir).ok()?;
    std::fs::read_dir(proc_root.join(pid.to_string()).join("fd"))
        .ok()?
        .flatten()
        .filter_map(|e| std::fs::read_link(e.path()).ok())
        .find(|t| t.parent().is_some_and(|p| p == canon || p == dir) && is_log(t) && t.exists())
}

/// The newest log in `dir`, or `current` while it is still written.
pub fn newest(dir: &Path, current: Option<&Path>, now: SystemTime) -> Option<PathBuf> {
    if let Some(c) = current
        && modified(c).is_some_and(|t| now.duration_since(t).unwrap_or_default() < LIVE)
    {
        return Some(c.to_path_buf());
    }
    std::fs::read_dir(dir)
        .ok()?
        .flatten()
        .map(|e| e.path())
        .filter(|p| is_log(p))
        .filter_map(|p| Some((modified(&p)?, p)))
        .max()
        .map(|(_, p)| p)
}

fn modified(p: &Path) -> Option<SystemTime> {
    std::fs::metadata(p).ok()?.modified().ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn touch(p: &Path, ago: u64) {
        std::fs::write(p, "x\n").unwrap();
        let f = std::fs::File::options().append(true).open(p).unwrap();
        f.set_modified(SystemTime::now() - Duration::from_secs(ago))
            .unwrap();
    }

    #[test]
    fn held_finds_the_log_the_process_has_open() {
        let d = tempfile::tempdir().unwrap();
        let logs = d.path().join("mangohud");
        std::fs::create_dir(&logs).unwrap();
        let game = logs.join("game_1.csv");
        let other = logs.join("vkcube_1.csv");
        touch(&game, 0);
        touch(&other, 0);
        let fd = d.path().join("proc/42/fd");
        std::fs::create_dir_all(&fd).unwrap();
        std::os::unix::fs::symlink("/dev/null", fd.join("0")).unwrap();
        std::os::unix::fs::symlink(&game, fd.join("33")).unwrap();
        let proc_root = d.path().join("proc");
        assert_eq!(held(&proc_root, 42, &logs), Some(game.clone()));
        // Another process, or one without a log: none.
        assert_eq!(held(&proc_root, 7, &logs), None);
        std::fs::remove_file(fd.join("33")).unwrap();
        std::os::unix::fs::symlink(logs.join("game_summary.csv"), fd.join("34")).unwrap();
        assert_eq!(held(&proc_root, 42, &logs), None);
    }

    #[test]
    fn newest_keeps_a_live_log_and_skips_summaries() {
        let d = tempfile::tempdir().unwrap();
        let a = d.path().join("a.csv");
        let b = d.path().join("b.csv");
        touch(&a, 1);
        touch(&b, 0);
        touch(&d.path().join("b_summary.csv"), 0);
        let now = SystemTime::now();
        assert_eq!(newest(d.path(), None, now), Some(b.clone()));
        // a is still written: kept, even though b is newer.
        assert_eq!(newest(d.path(), Some(&a), now), Some(a.clone()));
        // a stopped: the newest again.
        touch(&a, 10);
        assert_eq!(newest(d.path(), Some(&a), now), Some(b));
        assert_eq!(newest(&d.path().join("nope"), None, now), None);
    }
}

//! Follows the game's MangoHud log in a directory (which one: `pick`):
//! switches when another becomes the game's, starts a file at its end
//! (only new rows count), starts over when a file shrinks, keeps a cut last
//! line for the next read, and deletes old logs (they would pile up
//! otherwise).

use std::io::{Read, Seek, SeekFrom};
use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime};

use super::csv::{self, Columns, Row};
use super::pick;

/// Logs not written for this long are deleted (not the one followed).
const KEEP: Duration = Duration::from_secs(600);
/// The header is within the first lines of a log.
const HEAD: u64 = 16 * 1024;
/// At most this much is read per poll; a bigger jump skips ahead.
const MAX_READ: u64 = 256 * 1024;
/// The game's open files are looked at every this many polls (2 s).
const SCAN_EVERY: u32 = 8;

pub struct Tail {
    dir: PathBuf,
    file: Option<PathBuf>,
    cols: Option<Columns>,
    offset: u64,
    partial: String,
    /// The game's process; `held`: `file` is the log it holds open.
    pid: Option<u32>,
    held: bool,
    scan_wait: u32,
    proc_root: PathBuf,
}

impl Tail {
    pub fn new(dir: PathBuf) -> Tail {
        Tail {
            dir,
            file: None,
            cols: None,
            offset: 0,
            partial: String::new(),
            pid: None,
            held: false,
            scan_wait: 0,
            proc_root: PathBuf::from("/proc"),
        }
    }

    /// The game's process (the session's pid), whose log wins.
    pub fn set_pid(&mut self, pid: Option<u32>) {
        if pid != self.pid {
            self.pid = pid;
            self.held = false;
            self.scan_wait = 0;
        }
    }

    /// The log to follow: the one the game holds open, else the newest.
    fn pick(&mut self) -> Option<PathBuf> {
        if self.held
            && let Some(f) = self.file.as_ref().filter(|f| f.exists())
        {
            return Some(f.clone());
        }
        self.held = false;
        if let Some(pid) = self.pid {
            if self.scan_wait == 0 {
                self.scan_wait = SCAN_EVERY;
                if let Some(p) = pick::held(&self.proc_root, pid, &self.dir) {
                    self.held = true;
                    return Some(p);
                }
            } else {
                self.scan_wait -= 1;
            }
        }
        pick::newest(&self.dir, self.file.as_deref(), SystemTime::now())
    }

    /// New rows since the last poll ([] when there is no log or nothing new).
    pub fn poll(&mut self) -> Vec<Row> {
        let Some(newest) = self.pick() else {
            self.file = None;
            return vec![];
        };
        if self.file.as_ref() != Some(&newest) {
            self.open(newest);
            return vec![];
        }
        self.read_new()
    }

    /// Deletes logs (and MangoHud's summaries) not written for `KEEP`,
    /// except the one followed. Returns how many went.
    pub fn clean(&self, now: SystemTime) -> usize {
        let Ok(entries) = std::fs::read_dir(&self.dir) else {
            return 0;
        };
        let mut gone = 0;
        for e in entries.flatten() {
            let p = e.path();
            if !is_csv(&p) || self.file.as_ref() == Some(&p) {
                continue;
            }
            let old = e
                .metadata()
                .and_then(|m| m.modified())
                .ok()
                .and_then(|t| now.duration_since(t).ok())
                .is_some_and(|age| age >= KEEP);
            if old && std::fs::remove_file(&p).is_ok() {
                gone += 1;
            }
        }
        gone
    }

    fn open(&mut self, path: PathBuf) {
        self.cols = header_of(&path);
        self.offset = std::fs::metadata(&path).map_or(0, |m| m.len());
        self.partial.clear();
        self.file = Some(path);
    }

    fn read_new(&mut self) -> Vec<Row> {
        let Some(path) = self.file.clone() else {
            return vec![];
        };
        let Ok(mut f) = std::fs::File::open(&path) else {
            self.file = None;
            return vec![];
        };
        let len = f.metadata().map_or(0, |m| m.len());
        if len < self.offset {
            // Rewritten: start over (header included).
            self.offset = 0;
            self.partial.clear();
            self.cols = None;
        }
        if len.saturating_sub(self.offset) > MAX_READ {
            self.offset = len - MAX_READ;
            self.partial.clear();
            // The first line read is cut: drop it below.
            self.partial.push('\u{0}');
        }
        let mut buf = String::new();
        if f.seek(SeekFrom::Start(self.offset)).is_err() || f.read_to_string(&mut buf).is_err() {
            return vec![];
        }
        self.offset += buf.len() as u64;
        let text = std::mem::take(&mut self.partial) + &buf;
        let (whole, rest) = match text.rfind('\n') {
            Some(i) => (&text[..=i], &text[i + 1..]),
            None => ("", text.as_str()),
        };
        let mut rows = vec![];
        for line in whole.lines() {
            if line.starts_with('\u{0}') {
                continue;
            }
            match self.cols {
                Some(c) => rows.extend(csv::row(c, line)),
                None => self.cols = csv::header(line),
            }
        }
        self.partial = rest.to_string();
        rows
    }
}

fn is_csv(p: &Path) -> bool {
    p.extension().is_some_and(|e| e == "csv")
}

fn header_of(path: &Path) -> Option<Columns> {
    let mut head = String::new();
    std::fs::File::open(path)
        .ok()?
        .take(HEAD)
        .read_to_string(&mut head)
        .ok()?;
    head.lines().find_map(csv::header)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    const HEADER: &str = "os,cpu\nLinux,x\nfps,frametime,cpu_load\n";

    fn append(p: &Path, s: &str) {
        let mut f = std::fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(p)
            .unwrap();
        f.write_all(s.as_bytes()).unwrap();
    }

    fn age(p: &Path, secs: u64) {
        let f = std::fs::File::options().append(true).open(p).unwrap();
        f.set_modified(SystemTime::now() - Duration::from_secs(secs))
            .unwrap();
    }

    #[test]
    fn follows_new_rows_only_and_keeps_cut_lines() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("Hades2_2026-11-22_14-00-00.csv");
        append(&p, &format!("{HEADER}100,10,5\n"));
        let mut t = Tail::new(d.path().into());
        // First sight: starts at the end, the old row is not counted.
        assert!(t.poll().is_empty());
        append(&p, "144,6.9,40\n120,8.3");
        let rows = t.poll();
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0].fps, 144.0);
        append(&p, ",41\n");
        assert_eq!(t.poll()[0].frametime_ms, 8.3);
        assert!(t.poll().is_empty());
    }

    #[test]
    fn switches_to_a_newer_log_and_starts_over_when_shrunk() {
        let d = tempfile::tempdir().unwrap();
        let a = d.path().join("a.csv");
        append(&a, HEADER);
        age(&a, 30);
        let mut t = Tail::new(d.path().into());
        t.poll();
        let b = d.path().join("b.csv");
        append(&b, HEADER);
        assert!(t.poll().is_empty()); // switched to b
        append(&b, "60,16.6,1\n");
        assert_eq!(t.poll().len(), 1);
        // Rewritten shorter: starts over, header included.
        std::fs::write(&b, "fps,frametime\n").unwrap();
        assert!(t.poll().is_empty());
        append(&b, "30,33.3\n");
        assert_eq!(t.poll()[0].fps, 30.0);
        // Summaries are never followed.
        append(&d.path().join("b_summary.csv"), "x\n");
        assert!(t.poll().is_empty());
    }

    #[test]
    fn missing_dir_and_cleanup() {
        let d = tempfile::tempdir().unwrap();
        let mut t = Tail::new(d.path().join("nope"));
        assert!(t.poll().is_empty());
        let mut t = Tail::new(d.path().into());
        let old = d.path().join("old.csv");
        let sum = d.path().join("old_summary.csv");
        let cur = d.path().join("cur.csv");
        append(&old, HEADER);
        append(&sum, "x\n");
        append(&cur, HEADER);
        age(&old, 700);
        age(&sum, 700);
        t.poll();
        assert_eq!(t.clean(SystemTime::now()), 2);
        assert!(cur.exists() && !old.exists());
    }

    #[test]
    fn follows_the_log_the_game_holds_open() {
        let d = tempfile::tempdir().unwrap();
        let logs = d.path().join("mangohud");
        std::fs::create_dir(&logs).unwrap();
        let game = logs.join("game.csv");
        let other = logs.join("vkcube.csv");
        append(&game, HEADER);
        append(&other, HEADER);
        let fd = d.path().join("proc/42/fd");
        std::fs::create_dir_all(&fd).unwrap();
        std::os::unix::fs::symlink(&game, fd.join("33")).unwrap();
        let mut t = Tail::new(logs.clone());
        t.proc_root = d.path().join("proc");
        t.set_pid(Some(42));
        t.poll();
        assert_eq!(t.file.as_ref(), Some(&game));
        // The other app writes too: the game's log stays.
        append(&other, "1000,1\n");
        append(&game, "60,16.6\n");
        let rows = t.poll();
        assert_eq!((rows.len(), rows[0].fps), (1, 60.0));
        // Another session without a held log: the newest live one.
        t.set_pid(Some(7));
        t.poll();
        assert!(t.file.is_some());
    }
}

//! One log per plugin, `$XDG_STATE_HOME/spectra/plugins/<name>.log`: its
//! stderr and Spectra's own lines (exits, restarts, bad lines), each with
//! the time. Kept small: past `MAX` bytes at start it moves to `.log.1`.

use std::collections::VecDeque;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};

const MAX: u64 = 256 * 1024;
/// Lines kept for Settings' card.
pub const TAIL: usize = 5;

#[derive(Clone)]
pub struct PluginLog {
    path: PathBuf,
    inner: Arc<Mutex<Inner>>,
}

struct Inner {
    file: Option<std::fs::File>,
    tail: VecDeque<String>,
}

impl PluginLog {
    /// `<dir>/<name>.log`; a log that can't open still keeps its tail.
    pub fn open(dir: &Path, name: &str) -> PluginLog {
        let path = dir.join(format!("{name}.log"));
        let file = (|| {
            std::fs::create_dir_all(dir)?;
            if std::fs::metadata(&path).is_ok_and(|m| m.len() > MAX) {
                std::fs::rename(&path, path.with_extension("log.1"))?;
            }
            std::fs::OpenOptions::new()
                .create(true)
                .append(true)
                .open(&path)
        })();
        let file = match file {
            Ok(f) => Some(f),
            Err(e) => {
                eprintln!("plugins: no log at {} ({e})", path.display());
                None
            }
        };
        PluginLog {
            path,
            inner: Arc::new(Mutex::new(Inner {
                file,
                tail: VecDeque::new(),
            })),
        }
    }

    pub fn path(&self) -> &Path {
        &self.path
    }

    pub fn line(&self, text: &str) {
        let at = chrono::Local::now().format("%H:%M:%S");
        let l = format!("{at} {}", text.trim_end());
        let mut i = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(f) = &mut i.file {
            let _ = writeln!(f, "{l}");
        }
        i.tail.push_back(l);
        while i.tail.len() > TAIL {
            i.tail.pop_front();
        }
    }

    pub fn tail(&self) -> Vec<String> {
        let i = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        i.tail.iter().cloned().collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn writes_keeps_a_tail_and_rotates() {
        let d = tempfile::tempdir().unwrap();
        let log = PluginLog::open(&d.path().join("plugins"), "vpn");
        for i in 0..7 {
            log.line(&format!("line {i}\n"));
        }
        let text = std::fs::read_to_string(log.path()).unwrap();
        assert_eq!(text.lines().count(), 7);
        let tail = log.tail();
        assert_eq!(tail.len(), TAIL);
        assert!(tail[4].ends_with(" line 6"), "{tail:?}");
        std::fs::write(log.path(), vec![b'x'; MAX as usize + 1]).unwrap();
        let again = PluginLog::open(&d.path().join("plugins"), "vpn");
        assert!(again.path().with_extension("log.1").exists());
        assert_eq!(std::fs::metadata(again.path()).unwrap().len(), 0);
    }
}

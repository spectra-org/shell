//! Analyses per picture, kept in one small JSON file so a wallpaper seen
//! before costs no decode. The key is the picture's path, modification time
//! and size (like the wallpaper thumbnails), so an edited picture is new.
//! Variant, mode and contrast are not in the key: the scheme is made from
//! the cached analysis in microseconds, so changing them needs no decode.

use std::collections::VecDeque;
use std::fs::Metadata;
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;

use serde::{Deserialize, Serialize};

use super::analyse::Analysis;

/// Pictures remembered; the oldest go first.
/// Every wallpaper is analysed ahead, so this covers big
/// folders; an entry is ~100 bytes.
pub const KEEP: usize = 4096;

pub fn key(path: &Path, meta: &Metadata) -> String {
    let mtime = meta
        .modified()
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map_or(0, |d| d.as_nanos());
    let text = format!("{}\0{mtime}\0{}", path.to_string_lossy(), meta.len());
    let h = text.bytes().fold(0xcbf2_9ce4_8422_2325u64, |h, b| {
        (h ^ u64::from(b)).wrapping_mul(0x0000_0100_0000_01b3)
    });
    format!("{h:016x}")
}

#[derive(Default, Serialize, Deserialize)]
struct Entries(VecDeque<(String, Analysis)>);

pub struct Cache {
    file: Option<PathBuf>,
    entries: Entries,
}

impl Cache {
    /// Reads `file` (none: memory only; unreadable: empty).
    pub fn open(file: Option<PathBuf>) -> Self {
        let entries = file
            .as_deref()
            .and_then(|f| std::fs::read_to_string(f).ok())
            .and_then(|t| serde_json::from_str(&t).ok())
            .unwrap_or_default();
        Self { file, entries }
    }

    pub fn get(&self, key: &str) -> Option<Analysis> {
        self.entries
            .0
            .iter()
            .find(|(k, _)| k == key)
            .map(|(_, a)| *a)
    }

    /// Remembers `a` (in memory; `save` writes the file). Returns the keys
    /// let go to make room.
    pub fn put(&mut self, key: String, a: Analysis) -> Vec<String> {
        self.entries.0.retain(|(k, _)| *k != key);
        self.entries.0.push_back((key, a));
        let mut gone = Vec::new();
        while self.entries.0.len() > KEEP {
            gone.extend(self.entries.0.pop_front().map(|(k, _)| k));
        }
        gone
    }

    /// Writes the file (once per batch, not per picture).
    pub fn save(&self) {
        if let Some(f) = &self.file {
            let text = serde_json::to_string(&self.entries).unwrap_or_default();
            if let Err(e) = spectra_core::fsutil::write_atomic(f, &text) {
                eprintln!("theme: writing {}: {e}", f.display());
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs::{File, FileTimes};
    use std::time::{Duration, SystemTime};

    fn a(seed: u32) -> Analysis {
        Analysis {
            seed,
            colourfulness: 30.0,
            tone: 40.0,
        }
    }

    #[test]
    fn key_changes_with_mtime_size_and_path() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("a.jpg");
        std::fs::write(&p, "x").unwrap();
        let k1 = key(&p, &p.metadata().unwrap());
        assert_eq!(k1, key(&p, &p.metadata().unwrap()));
        let t = SystemTime::UNIX_EPOCH + Duration::from_secs(1000);
        File::options()
            .write(true)
            .open(&p)
            .unwrap()
            .set_times(FileTimes::new().set_modified(t))
            .unwrap();
        let k2 = key(&p, &p.metadata().unwrap());
        assert_ne!(k1, k2);
        std::fs::write(&p, "xy").unwrap();
        File::options()
            .write(true)
            .open(&p)
            .unwrap()
            .set_times(FileTimes::new().set_modified(t))
            .unwrap();
        assert_ne!(k2, key(&p, &p.metadata().unwrap()));
        let q = d.path().join("b.jpg");
        std::fs::write(&q, "xy").unwrap();
        File::options()
            .write(true)
            .open(&q)
            .unwrap()
            .set_times(FileTimes::new().set_modified(t))
            .unwrap();
        assert_ne!(
            key(&p, &p.metadata().unwrap()),
            key(&q, &q.metadata().unwrap())
        );
    }

    #[test]
    fn survives_a_reopen_and_keeps_the_newest() {
        let d = tempfile::tempdir().unwrap();
        let f = d.path().join("spectra/theme-seeds.json");
        let mut c = Cache::open(Some(f.clone()));
        assert!(c.get("k").is_none());
        c.put("k".into(), a(1));
        c.put("k".into(), a(2));
        assert!(
            Cache::open(Some(f.clone())).get("k").is_none(),
            "not saved yet"
        );
        c.save();
        let c = Cache::open(Some(f.clone()));
        assert_eq!(c.get("k"), Some(a(2)));
        let mut c = Cache::open(Some(f));
        for i in 0..(KEEP as u32 + 5) {
            c.put(format!("n{i}"), a(i));
        }
        assert!(c.get("k").is_none());
        assert!(c.get("n0").is_none());
        assert_eq!(c.get(&format!("n{}", KEEP + 4)), Some(a(KEEP as u32 + 4)));
    }

    #[test]
    fn a_broken_file_is_empty() {
        let d = tempfile::tempdir().unwrap();
        let f = d.path().join("s.json");
        std::fs::write(&f, "{{nope").unwrap();
        assert!(Cache::open(Some(f)).get("k").is_none());
    }
}

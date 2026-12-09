//! When each finger was added: fprintd keeps no date, so Spectra keeps one
//! per finger in `<state>/fingerprints.json`. A failed write is logged only.

use std::collections::BTreeMap;
use std::path::PathBuf;

use serde::{Deserialize, Serialize};

#[derive(Serialize, Deserialize, Default)]
struct File {
    version: u32,
    added: BTreeMap<String, u64>,
}

pub struct Dates {
    path: PathBuf,
    added: BTreeMap<String, u64>,
}

impl Dates {
    pub fn load(path: PathBuf) -> Dates {
        let added = std::fs::read(&path)
            .ok()
            .and_then(|b| serde_json::from_slice::<File>(&b).ok())
            .map(|f| f.added)
            .unwrap_or_default();
        Dates { path, added }
    }

    pub fn get(&self, finger: &str) -> Option<u64> {
        self.added.get(finger).copied()
    }

    pub fn add(&mut self, finger: &str, at: u64) {
        self.added.insert(finger.to_string(), at);
        self.save();
    }

    /// Keeps only `fingers` (one removed with another tool loses its date).
    pub fn keep(&mut self, fingers: &[String]) {
        let before = self.added.len();
        self.added.retain(|f, _| fingers.contains(f));
        if self.added.len() != before {
            self.save();
        }
    }

    fn save(&self) {
        let f = File {
            version: 1,
            added: self.added.clone(),
        };
        let write = || -> std::io::Result<()> {
            if let Some(d) = self.path.parent() {
                std::fs::create_dir_all(d)?;
            }
            let tmp = self.path.with_extension("json.tmp");
            std::fs::write(&tmp, serde_json::to_vec_pretty(&f)?)?;
            std::fs::rename(&tmp, &self.path)
        };
        if let Err(e) = write() {
            eprintln!("fingerprint: {}: {e}", self.path.display());
        }
    }
}

pub fn now() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn kept_across_loads_and_pruned() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("s/fingerprints.json");
        let mut a = Dates::load(p.clone());
        a.add("right-thumb", 10);
        a.add("left-thumb", 20);
        let mut b = Dates::load(p.clone());
        assert_eq!(b.get("right-thumb"), Some(10));
        b.keep(&["left-thumb".to_string()]);
        let c = Dates::load(p);
        assert_eq!(c.get("right-thumb"), None);
        assert_eq!(c.get("left-thumb"), Some(20));
    }

    #[test]
    fn a_broken_file_is_empty() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("f.json");
        std::fs::write(&p, "{").unwrap();
        assert_eq!(Dates::load(p).get("x"), None);
    }
}

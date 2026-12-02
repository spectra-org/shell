//! Each picture's quantized colours (the 128 the seed is scored from), kept
//! so several wallpapers' colours can be merged without a decode. One small
//! binary file per picture (by the analysis cache's key), written once and
//! read on demand: 128 x 8 bytes is too much for the one analysis file that
//! is rewritten per batch.

use std::path::{Path, PathBuf};

use material_colors::color::Rgb;

/// Colours and their pixel counts.
pub type Histogram = Vec<(Rgb, u32)>;

pub fn encode(h: &Histogram) -> Vec<u8> {
    h.iter()
        .flat_map(|(c, n)| {
            let mut b = [0u8; 8];
            b[..4].copy_from_slice(&(c.as_u32() & 0xff_ffff).to_le_bytes());
            b[4..].copy_from_slice(&n.to_le_bytes());
            b
        })
        .collect()
}

/// `None` for a length that is no whole number of entries.
pub fn decode(b: &[u8]) -> Option<Histogram> {
    let (entries, rest) = b.as_chunks::<8>();
    if !rest.is_empty() {
        return None;
    }
    Some(
        entries
            .iter()
            .map(|c| {
                let rgb = u32::from_le_bytes([c[0], c[1], c[2], c[3]]);
                let n = u32::from_le_bytes([c[4], c[5], c[6], c[7]]);
                (Rgb::from_u32(rgb), n)
            })
            .collect(),
    )
}

/// The histogram files; with no directory nothing is kept.
pub struct Store {
    dir: Option<PathBuf>,
}

impl Store {
    pub fn new(dir: Option<PathBuf>) -> Self {
        Self { dir }
    }

    /// Next to the analysis file: `<cache>/theme-hists/`.
    pub fn beside(seeds: Option<&Path>) -> Self {
        Self::new(seeds.and_then(Path::parent).map(|d| d.join("theme-hists")))
    }

    fn file(&self, key: &str) -> Option<PathBuf> {
        Some(self.dir.as_ref()?.join(format!("{key}.bin")))
    }

    pub fn has(&self, key: &str) -> bool {
        self.file(key).is_some_and(|f| f.exists())
    }

    pub fn get(&self, key: &str) -> Option<Histogram> {
        decode(&std::fs::read(self.file(key)?).ok()?)
    }

    pub fn put(&self, key: &str, h: &Histogram) {
        let (Some(dir), Some(f)) = (&self.dir, self.file(key)) else {
            return;
        };
        let r = std::fs::create_dir_all(dir).and_then(|()| std::fs::write(&f, encode(h)));
        if let Err(e) = r {
            eprintln!("theme: writing {}: {e}", f.display());
        }
    }

    /// For keys the analysis cache let go.
    pub fn remove(&self, key: &str) {
        if let Some(f) = self.file(key) {
            let _ = std::fs::remove_file(f);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn h() -> Histogram {
        vec![(Rgb::new(1, 2, 3), 7), (Rgb::new(255, 0, 128), 70_000)]
    }

    #[test]
    fn round_trips() {
        assert_eq!(decode(&encode(&h())), Some(h()));
        assert_eq!(encode(&h()).len(), 16);
        assert_eq!(decode(&[0; 7]), None);
    }

    #[test]
    fn kept_per_key_beside_the_analyses() {
        let d = tempfile::tempdir().unwrap();
        let s = Store::beside(Some(&d.path().join("theme-seeds.json")));
        assert!(!s.has("k"));
        assert_eq!(s.get("k"), None);
        s.put("k", &h());
        assert!(d.path().join("theme-hists/k.bin").exists());
        assert!(s.has("k"));
        assert_eq!(s.get("k"), Some(h()));
        s.remove("k");
        assert!(!s.has("k"));
    }

    #[test]
    fn without_a_directory_nothing_is_kept() {
        let s = Store::beside(None);
        s.put("k", &h());
        assert!(!s.has("k"));
    }
}

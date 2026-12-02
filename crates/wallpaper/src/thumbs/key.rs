//! A thumbnail's file name: a stable hash (FNV-1a, 64 bit) of the picture's
//! path, modification time and size, and the thumbnail size, so an edited or
//! replaced picture (or a new size) gets a new file.

use std::fs::Metadata;
use std::path::Path;
use std::time::UNIX_EPOCH;

use super::{HEIGHT, WIDTH};

pub fn key(path: &Path, meta: &Metadata) -> String {
    let mtime = meta
        .modified()
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map_or(0, |d| d.as_nanos());
    let text = format!(
        "{}\0{mtime}\0{}\0{WIDTH}x{HEIGHT}",
        path.to_string_lossy(),
        meta.len()
    );
    format!("{:016x}", fnv1a(text.as_bytes()))
}

fn fnv1a(bytes: &[u8]) -> u64 {
    bytes.iter().fold(0xcbf2_9ce4_8422_2325, |h, b| {
        (h ^ u64::from(*b)).wrapping_mul(0x0000_0100_0000_01b3)
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs::{File, FileTimes};
    use std::time::{Duration, SystemTime};

    fn set_mtime(p: &Path, secs: u64) {
        let t = SystemTime::UNIX_EPOCH + Duration::from_secs(secs);
        File::options()
            .write(true)
            .open(p)
            .unwrap()
            .set_times(FileTimes::new().set_modified(t))
            .unwrap();
    }

    #[test]
    fn stable_and_hex() {
        assert_eq!(fnv1a(b""), 0xcbf2_9ce4_8422_2325);
        assert_eq!(fnv1a(b"a"), 0xaf63_dc4c_8601_ec8c);
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("a.jpg");
        std::fs::write(&p, "x").unwrap();
        let k = key(&p, &p.metadata().unwrap());
        assert_eq!(k.len(), 16);
        assert!(k.chars().all(|c| c.is_ascii_hexdigit()));
        assert_eq!(k, key(&p, &p.metadata().unwrap()));
    }

    #[test]
    fn changes_with_path_mtime_and_size() {
        let d = tempfile::tempdir().unwrap();
        let a = d.path().join("a.jpg");
        let b = d.path().join("b.jpg");
        std::fs::write(&a, "x").unwrap();
        std::fs::write(&b, "x").unwrap();
        set_mtime(&a, 1000);
        set_mtime(&b, 1000);
        let ka = key(&a, &a.metadata().unwrap());
        assert_ne!(ka, key(&b, &b.metadata().unwrap()), "path");
        set_mtime(&a, 2000);
        let k2 = key(&a, &a.metadata().unwrap());
        assert_ne!(ka, k2, "mtime");
        std::fs::write(&a, "xy").unwrap();
        set_mtime(&a, 2000);
        assert_ne!(k2, key(&a, &a.metadata().unwrap()), "size");
    }
}

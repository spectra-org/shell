//! Runtime choices (120): what the user picked while Spectra runs (a
//! widget's monitor, a wallpaper, the sharing wallpaper, a private folder,
//! launch counts), kept per module in a small JSON file under
//! `$XDG_STATE_HOME/spectra/`. The config's keys are the defaults a choice
//! overrides, so the config never has to name a connector, file or folder.
//! A missing file starts from the default; an unreadable one too, and is
//! kept beside as `<file>.corrupt`.

use std::path::Path;

use serde::Serialize;
use serde::de::DeserializeOwned;

/// The saved choices at `path` (JSON), else `T::default()`. `who` prefixes
/// the log lines.
pub fn load<T: DeserializeOwned + Default>(path: &Path, who: &str) -> T {
    load_with(path, who, |b| serde_json::from_slice(b).ok())
}

/// `load` with its own parser (`None`: unreadable).
pub fn load_with<T: Default>(path: &Path, who: &str, parse: impl Fn(&[u8]) -> Option<T>) -> T {
    let bytes = match std::fs::read(path) {
        Ok(b) => b,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            eprintln!("{who}: nothing saved at {}; starting empty", path.display());
            return T::default();
        }
        Err(e) => {
            eprintln!("{who}: cannot read {} ({e})", path.display());
            Vec::new()
        }
    };
    if let Some(v) = parse(&bytes) {
        return v;
    }
    eprintln!("{who}: {} is unreadable; starting empty", path.display());
    let bak = path.with_extension("json.corrupt");
    if let Err(e) = std::fs::rename(path, &bak) {
        eprintln!("{who}: could not keep {}: {e}", bak.display());
    }
    T::default()
}

/// Writes `value` to `path` atomically; a failure is logged, not fatal.
pub fn save<T: Serialize>(path: &Path, value: &T, who: &str) {
    let json = match serde_json::to_string(value) {
        Ok(j) => j,
        Err(e) => {
            eprintln!("{who}: could not encode {}: {e}", path.display());
            return;
        }
    };
    if let Err(e) = crate::fsutil::write_atomic(path, &json) {
        eprintln!("{who}: could not save {}: {e}", path.display());
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::BTreeMap;

    type M = BTreeMap<String, String>;

    #[test]
    fn missing_is_default_and_round_trips() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("a/x.json");
        assert!(load::<M>(&p, "t").is_empty());
        let mut m = M::new();
        m.insert("media".into(), "serial:1".into());
        save(&p, &m, "t");
        assert_eq!(load::<M>(&p, "t"), m);
    }

    #[test]
    fn corrupt_is_kept_aside() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("x.json");
        std::fs::write(&p, "garbage").unwrap();
        assert!(load::<M>(&p, "t").is_empty());
        assert!(dir.path().join("x.json.corrupt").exists());
        assert!(!p.exists());
    }
}

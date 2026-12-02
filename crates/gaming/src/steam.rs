//! Steam-launched process detection via `/proc/<pid>/environ`.

use std::collections::{HashMap, HashSet};
use std::path::PathBuf;

/// True if `SteamAppId` or `SteamGameId` is set to something other than
/// `""` or `"0"`. `environ` is NUL-separated `KEY=VALUE` bytes (not
/// necessarily UTF-8).
pub fn is_steam_env(environ: &[u8]) -> bool {
    environ.split(|&b| b == 0).any(|entry| {
        let Some(eq) = entry.iter().position(|&b| b == b'=') else {
            return false;
        };
        let (key, value) = (&entry[..eq], &entry[eq + 1..]);
        (key == b"SteamAppId" || key == b"SteamGameId") && !value.is_empty() && value != b"0"
    })
}

/// Per-pid cache of "does this process carry a Steam game environment".
pub struct SteamEnv {
    proc_root: PathBuf,
    cache: HashMap<i32, bool>,
}

impl SteamEnv {
    pub fn new(proc_root: PathBuf) -> SteamEnv {
        SteamEnv {
            proc_root,
            cache: HashMap::new(),
        }
    }

    /// Unreadable or missing environ counts as "not Steam" (and is cached).
    pub fn is_steam(&mut self, pid: i32) -> bool {
        if pid <= 0 {
            return false;
        }
        let root = &self.proc_root;
        *self.cache.entry(pid).or_insert_with(|| {
            std::fs::read(root.join(pid.to_string()).join("environ"))
                .map(|e| is_steam_env(&e))
                .unwrap_or(false)
        })
    }

    /// Forget pids that are no longer alive, so reused pids are re-read.
    pub fn retain(&mut self, live: &HashSet<i32>) {
        self.cache.retain(|pid, _| live.contains(pid));
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashSet;
    use std::fs;

    fn root_with(pid: i32, environ: &[u8]) -> tempfile::TempDir {
        let d = tempfile::tempdir().unwrap();
        fs::create_dir(d.path().join(pid.to_string())).unwrap();
        fs::write(d.path().join(pid.to_string()).join("environ"), environ).unwrap();
        d
    }

    #[test]
    fn app_id_counts() {
        assert!(is_steam_env(b"PATH=/bin\0SteamAppId=1133870\0"));
    }

    #[test]
    fn game_id_counts_when_app_id_zero() {
        assert!(is_steam_env(b"SteamAppId=0\0SteamGameId=1234\0"));
    }

    #[test]
    fn zero_or_missing_is_not_steam() {
        assert!(!is_steam_env(b"SteamAppId=0\0"));
        assert!(!is_steam_env(b"HOME=/x\0"));
        assert!(!is_steam_env(b""));
    }

    #[test]
    fn non_utf8_bytes_ok() {
        assert!(is_steam_env(b"X=\xff\xfe\0SteamAppId=7\0"));
    }

    #[test]
    fn reads_proc_root() {
        let d = root_with(123, b"SteamAppId=5\0");
        let mut s = SteamEnv::new(d.path().into());
        assert!(s.is_steam(123));
        assert!(!s.is_steam(456));
    }

    #[test]
    fn non_positive_pid_false() {
        let d = tempfile::tempdir().unwrap();
        fs::create_dir(d.path().join("0")).unwrap();
        fs::write(d.path().join("0/environ"), b"SteamAppId=5\0").unwrap();
        let mut s = SteamEnv::new(d.path().into());
        assert!(!s.is_steam(0));
        assert!(!s.is_steam(-1));
    }

    #[test]
    fn cache_dropped_for_dead_pid() {
        let d = root_with(123, b"SteamAppId=5\0");
        let mut s = SteamEnv::new(d.path().into());
        assert!(s.is_steam(123));
        fs::write(d.path().join("123/environ"), b"HOME=/x\0").unwrap();
        assert!(s.is_steam(123), "cached");
        s.retain(&HashSet::new());
        assert!(!s.is_steam(123));
    }
}

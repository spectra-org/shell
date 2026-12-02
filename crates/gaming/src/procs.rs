//! Process names and ancestry from `/proc`. Only the
//! executable link, `comm`, `stat` and (through `SteamEnv`) the two Steam
//! variables are read; nothing is logged or stored.

use std::collections::{HashMap, HashSet};
use std::path::PathBuf;

use crate::desktop::norm;
use crate::steam::SteamEnv;

/// How far up the parent chain to look.
const MAX_DEPTH: usize = 32;

#[derive(Clone, Debug, PartialEq)]
pub enum Ancestry {
    /// A parent carries `SteamAppId`/`SteamGameId`.
    Steam,
    /// The process or a parent is this launcher (as configured).
    Launcher(String),
    None,
}

pub struct Procs {
    root: PathBuf,
    pub steam: SteamEnv,
    names: HashMap<i32, Vec<String>>,
    ancestry: HashMap<i32, Ancestry>,
}

impl Procs {
    pub fn new(root: PathBuf) -> Procs {
        Procs {
            steam: SteamEnv::new(root.clone()),
            root,
            names: HashMap::new(),
            ancestry: HashMap::new(),
        }
    }

    /// The executable's basename and `comm`, normalized (`desktop::norm`),
    /// without duplicates. Cached per pid.
    pub fn names(&mut self, pid: i32) -> Vec<String> {
        if pid <= 0 {
            return Vec::new();
        }
        if let Some(n) = self.names.get(&pid) {
            return n.clone();
        }
        let n = read_names(&self.root, pid);
        self.names.insert(pid, n.clone());
        n
    }

    /// The process itself or a parent is one of `launchers`, or a parent
    /// carries Steam's environment. Cached per pid.
    pub fn ancestry(&mut self, pid: i32, launchers: &[String]) -> Ancestry {
        if pid <= 0 {
            return Ancestry::None;
        }
        if let Some(a) = self.ancestry.get(&pid) {
            return a.clone();
        }
        let a = self.walk(pid, launchers);
        self.ancestry.insert(pid, a.clone());
        a
    }

    fn walk(&mut self, pid: i32, launchers: &[String]) -> Ancestry {
        if let Some(l) = launcher_of(&read_names(&self.root, pid), launchers) {
            return Ancestry::Launcher(l);
        }
        let mut cur = pid;
        for _ in 0..MAX_DEPTH {
            let Some(pp) = parent(&self.root, cur) else {
                break;
            };
            if pp <= 1 || pp == cur {
                break;
            }
            if self.steam.is_steam(pp) {
                return Ancestry::Steam;
            }
            if let Some(l) = launcher_of(&read_names(&self.root, pp), launchers) {
                return Ancestry::Launcher(l);
            }
            cur = pp;
        }
        Ancestry::None
    }

    /// Forget pids that are no longer windows, so reused pids are re-read.
    pub fn retain(&mut self, live: &HashSet<i32>) {
        self.steam.retain(live);
        self.names.retain(|p, _| live.contains(p));
        self.ancestry.retain(|p, _| live.contains(p));
    }
}

/// `comm` is cut to 15 bytes, so a cut name matches a longer launcher name.
fn launcher_of(names: &[String], launchers: &[String]) -> Option<String> {
    launchers
        .iter()
        .find(|l| {
            let l = norm(l);
            names
                .iter()
                .any(|n| *n == l || (n.len() >= 15 && l.starts_with(n.as_str())))
        })
        .cloned()
}

fn read_names(root: &std::path::Path, pid: i32) -> Vec<String> {
    let dir = root.join(pid.to_string());
    let mut out = Vec::new();
    if let Ok(exe) = std::fs::read_link(dir.join("exe"))
        && let Some(b) = exe.file_name().and_then(|b| b.to_str())
    {
        // A replaced binary shows as "foo (deleted)".
        out.push(norm(b.strip_suffix(" (deleted)").unwrap_or(b)));
    }
    if let Ok(c) = std::fs::read_to_string(dir.join("comm")) {
        let c = norm(c.trim_end_matches('\n'));
        if !c.is_empty() && !out.contains(&c) {
            out.push(c);
        }
    }
    // Programs run by a runtime (dotnet Foo.dll, java -jar foo.jar,
    // python foo.py): the first few arguments' basenames, extension off.
    if let Ok(raw) = std::fs::read(dir.join("cmdline")) {
        for arg in raw.split(|&b| b == 0).skip(1).take(4) {
            let Ok(a) = std::str::from_utf8(arg) else {
                continue;
            };
            if a.starts_with('-') || a.is_empty() {
                continue;
            }
            let b = a.rsplit('/').next().unwrap_or(a);
            let stem = [".dll", ".exe", ".jar", ".py", ".x86_64", ".x86", ".sh"]
                .iter()
                .find_map(|x| b.strip_suffix(x))
                .unwrap_or(b);
            let n = norm(stem);
            if !n.is_empty() && !out.contains(&n) {
                out.push(n);
            }
        }
    }
    out
}

/// The parent pid from `stat` (`pid (comm) state ppid ...`; comm may hold
/// spaces and parentheses, so it is skipped up to the last `)`).
fn parent(root: &std::path::Path, pid: i32) -> Option<i32> {
    let s = std::fs::read_to_string(root.join(pid.to_string()).join("stat")).ok()?;
    parse_ppid(&s)
}

pub fn parse_ppid(stat: &str) -> Option<i32> {
    let rest = &stat[stat.rfind(')')? + 1..];
    rest.split_whitespace().nth(1)?.parse().ok()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    struct Fake(tempfile::TempDir);

    impl Fake {
        fn new() -> Fake {
            Fake(tempfile::tempdir().unwrap())
        }
        fn proc(&self, pid: i32, ppid: i32, comm: &str, exe: Option<&str>, env: &[u8]) -> &Self {
            let d = self.0.path().join(pid.to_string());
            fs::create_dir_all(&d).unwrap();
            fs::write(d.join("stat"), format!("{pid} ({comm}) S {ppid} 1 1 0")).unwrap();
            fs::write(d.join("comm"), format!("{comm}\n")).unwrap();
            fs::write(d.join("environ"), env).unwrap();
            if let Some(e) = exe {
                std::os::unix::fs::symlink(e, d.join("exe")).unwrap();
            }
            self
        }
        fn procs(&self) -> Procs {
            Procs::new(self.0.path().into())
        }
    }

    fn launchers() -> Vec<String> {
        crate::detect::Config::default().launchers
    }

    #[test]
    fn ppid_skips_odd_comm() {
        assert_eq!(parse_ppid("12 (a) b (c) S 34 1 1"), Some(34));
        assert_eq!(parse_ppid("garbage"), None);
    }

    #[test]
    fn names_include_runtime_arguments() {
        // Vintage Story runs as `dotnet /nix/store/.../Vintagestory.dll`.
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("7");
        std::fs::create_dir(&p).unwrap();
        std::fs::write(p.join("comm"), "dotnet\n").unwrap();
        std::fs::write(
            p.join("cmdline"),
            b"/x/bin/dotnet\0--roll-forward\0/s/share/vintagestory/Vintagestory.dll\0",
        )
        .unwrap();
        let names = Procs::new(d.path().to_path_buf()).names(7);
        assert!(names.contains(&"dotnet".to_string()));
        assert!(names.contains(&"vintagestory".to_string()));
        assert!(!names.iter().any(|n| n.starts_with("roll")));
    }

    #[test]
    fn names_from_exe_and_comm() {
        let f = Fake::new();
        f.proc(
            10,
            1,
            "Vintagestory",
            Some("/nix/store/x/bin/.vintagestory-wrapped"),
            b"",
        );
        assert_eq!(f.procs().names(10), vec!["vintagestory".to_string()]);
        assert!(f.procs().names(99).is_empty());
    }

    #[test]
    fn steam_parent_found() {
        let f = Fake::new();
        f.proc(100, 50, "game", None, b"HOME=/x\0")
            .proc(50, 20, "reaper", None, b"SteamAppId=7\0")
            .proc(20, 1, "steam", None, b"");
        assert_eq!(f.procs().ancestry(100, &launchers()), Ancestry::Steam);
    }

    #[test]
    fn launcher_parent_and_self() {
        let f = Fake::new();
        f.proc(100, 50, "Game.exe", None, b"")
            .proc(50, 1, "lutris", None, b"");
        assert_eq!(
            f.procs().ancestry(100, &launchers()),
            Ancestry::Launcher("lutris".into())
        );
        let f = Fake::new();
        f.proc(7, 1, "Game.exe", Some("/usr/bin/wine64-preloader"), b"");
        assert_eq!(
            f.procs().ancestry(7, &launchers()),
            Ancestry::Launcher("wine64-preloader".into())
        );
    }

    #[test]
    fn cut_comm_matches_long_launcher() {
        let f = Fake::new();
        f.proc(100, 50, "x", None, b"")
            .proc(50, 1, "wine64-preloade", None, b"");
        assert_eq!(
            f.procs().ancestry(100, &launchers()),
            Ancestry::Launcher("wine64-preloader".into())
        );
    }

    #[test]
    fn plain_chain_is_none_and_loops_stop() {
        let f = Fake::new();
        f.proc(100, 50, "kitty", None, b"")
            .proc(50, 1, "systemd", None, b"");
        assert_eq!(f.procs().ancestry(100, &launchers()), Ancestry::None);
        let f = Fake::new();
        f.proc(5, 6, "a", None, b"").proc(6, 5, "b", None, b"");
        assert_eq!(f.procs().ancestry(5, &launchers()), Ancestry::None);
        assert_eq!(f.procs().ancestry(0, &launchers()), Ancestry::None);
    }

    #[test]
    fn cached_until_retain() {
        let f = Fake::new();
        f.proc(100, 1, "kitty", None, b"");
        let mut p = f.procs();
        assert_eq!(p.ancestry(100, &launchers()), Ancestry::None);
        fs::write(f.0.path().join("100/comm"), "gamescope\n").unwrap();
        assert_eq!(p.ancestry(100, &launchers()), Ancestry::None, "cached");
        p.retain(&HashSet::new());
        assert_eq!(
            p.ancestry(100, &launchers()),
            Ancestry::Launcher("gamescope".into())
        );
    }
}

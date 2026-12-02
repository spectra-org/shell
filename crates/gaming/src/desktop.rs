//! Desktop files: a plain reader of the `[Desktop Entry]` group
//! and an index from window class or executable name to an entry.

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant, SystemTime};

#[derive(Clone, Debug, PartialEq)]
pub struct Entry {
    /// Desktop id: the path below `applications/` without `.desktop`, `/` as `-`.
    pub id: String,
    pub name: String,
    pub game: bool,
    pub wm_class: Option<String>,
    /// Normalized basename of the `Exec` command (see `exec_name`).
    pub exec: Option<String>,
}

/// Parses one desktop file. `None` for no `[Desktop Entry]` group or `Hidden=true`
/// (a hidden entry masks the same id further down the search path).
pub fn parse(id: &str, text: &str) -> Option<Entry> {
    let mut in_group = false;
    let mut seen = false;
    let mut e = Entry {
        id: id.into(),
        name: String::new(),
        game: false,
        wm_class: None,
        exec: None,
    };
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with('[') {
            in_group = line == "[Desktop Entry]";
            seen |= in_group;
            continue;
        }
        if !in_group {
            continue;
        }
        let Some((k, v)) = line.split_once('=') else {
            continue;
        };
        let v = v.trim();
        match k.trim() {
            "Name" => e.name = v.into(),
            "Categories" => e.game = v.split(';').any(|c| c.trim() == "Game"),
            "StartupWMClass" if !v.is_empty() => e.wm_class = Some(v.into()),
            "Exec" => e.exec = exec_name(v),
            "Hidden" if v == "true" => return None,
            _ => {}
        }
    }
    if !seen {
        return None;
    }
    if e.name.is_empty() {
        e.name = id.into();
    }
    Some(e)
}

/// The command's basename, skipping `env` and `KEY=VALUE` words; quotes are
/// stripped. Normalized like process names (`norm`).
pub fn exec_name(exec: &str) -> Option<String> {
    let words = words(exec);
    let mut it = words.iter().map(String::as_str);
    let mut w = it.next()?;
    if base(w) == "env" {
        w = it.find(|w| !w.contains('=') && !w.starts_with('-'))?;
    }
    let n = norm(base(w));
    (!n.is_empty()).then_some(n)
}

/// Splits on whitespace; a `"..."` part keeps its spaces (no escapes).
fn words(s: &str) -> Vec<String> {
    let mut out = Vec::new();
    let mut cur = String::new();
    let mut quoted = false;
    let mut any = false;
    for c in s.chars() {
        match c {
            '"' => {
                quoted = !quoted;
                any = true;
            }
            c if c.is_whitespace() && !quoted => {
                if any {
                    out.push(std::mem::take(&mut cur));
                    any = false;
                }
            }
            c => {
                cur.push(c);
                any = true;
            }
        }
    }
    if any {
        out.push(cur);
    }
    out
}

fn base(p: &str) -> &str {
    p.rsplit('/').next().unwrap_or(p)
}

/// Lowercase, without Nix's wrapper decoration (`.foo-wrapped` -> `foo`).
pub fn norm(name: &str) -> String {
    let n = name.strip_prefix('.').unwrap_or(name);
    let n = n.strip_suffix("-wrapped").unwrap_or(n);
    n.to_lowercase()
}

/// Lowercase letters and digits only: "Vintage Story", "vintage-story" and
/// "VintageStory" all become "vintagestory".
pub fn squash(name: &str) -> String {
    name.chars()
        .filter(|c| c.is_alphanumeric())
        .flat_map(char::to_lowercase)
        .collect()
}

/// Commands too generic to name an app by (many apps run through them).
const GENERIC: &[&str] = &[
    "sh",
    "bash",
    "env",
    "flatpak",
    "steam",
    "java",
    "python",
    "python3",
    "dotnet",
    "mono",
    "wine",
    "wine64",
    "wine64-preloader",
    "xdg-open",
    "gtk-launch",
    "appimage-run",
    "steam-run",
];

/// The applications directories, most important first: `$XDG_DATA_HOME`
/// (default `~/.local/share`), then each of `$XDG_DATA_DIRS`
/// (default `/usr/local/share:/usr/share`).
pub fn dirs_from(
    data_home: Option<&str>,
    home: Option<&str>,
    data_dirs: Option<&str>,
) -> Vec<PathBuf> {
    let mut out = Vec::new();
    match (data_home.filter(|s| !s.is_empty()), home) {
        (Some(h), _) => out.push(PathBuf::from(h)),
        (None, Some(home)) => out.push(Path::new(home).join(".local/share")),
        (None, None) => {}
    }
    let dirs = data_dirs
        .filter(|s| !s.is_empty())
        .unwrap_or("/usr/local/share:/usr/share");
    out.extend(dirs.split(':').filter(|s| !s.is_empty()).map(PathBuf::from));
    out.into_iter().map(|d| d.join("applications")).collect()
}

pub fn system_dirs() -> Vec<PathBuf> {
    let get = |k| std::env::var(k).ok();
    dirs_from(
        get("XDG_DATA_HOME").as_deref(),
        get("HOME").as_deref(),
        get("XDG_DATA_DIRS").as_deref(),
    )
}

#[derive(Default)]
pub struct Index {
    entries: Vec<Entry>,
    by_id: HashMap<String, usize>,
    by_wm_class: HashMap<String, usize>,
    /// Squashed id, `StartupWMClass` and `Name` (see `squash`): "Vintage
    /// Story" finds vintagestory.desktop.
    by_squashed: HashMap<String, usize>,
    /// Only commands exactly one entry runs, and none of `GENERIC`.
    by_exec: HashMap<String, usize>,
}

impl Index {
    pub fn build(entries: Vec<Entry>) -> Index {
        let mut ix = Index::default();
        let mut execs: HashMap<String, Option<usize>> = HashMap::new();
        for (i, e) in entries.iter().enumerate() {
            ix.by_id.entry(e.id.to_lowercase()).or_insert(i);
            if let Some(c) = &e.wm_class {
                ix.by_wm_class.entry(c.to_lowercase()).or_insert(i);
            }
            for k in [
                Some(e.id.as_str()),
                e.wm_class.as_deref(),
                Some(e.name.as_str()),
            ]
            .into_iter()
            .flatten()
            {
                let s = squash(k);
                if !s.is_empty() {
                    ix.by_squashed.entry(s).or_insert(i);
                }
            }
            if let Some(x) = &e.exec
                && !GENERIC.contains(&x.as_str())
            {
                execs
                    .entry(x.clone())
                    .and_modify(|v| *v = None)
                    .or_insert(Some(i));
            }
        }
        ix.by_exec = execs
            .into_iter()
            .filter_map(|(k, v)| v.map(|i| (k, i)))
            .collect();
        ix.entries = entries;
        ix
    }

    /// Reads every `*.desktop` below `dirs` (two levels of subdirectories);
    /// the first file for an id wins. Unreadable files are skipped.
    pub fn scan(dirs: &[PathBuf]) -> Index {
        let mut seen = std::collections::HashSet::new();
        let mut entries = Vec::new();
        for d in dirs {
            let mut files = Vec::new();
            collect(d, "", 0, &mut files);
            files.sort();
            for (id, path) in files {
                if !seen.insert(id.clone()) {
                    continue;
                }
                let Ok(text) = std::fs::read_to_string(&path) else {
                    continue;
                };
                if let Some(e) = parse(&id, &text) {
                    entries.push(e);
                }
            }
        }
        Index::build(entries)
    }

    pub fn len(&self) -> usize {
        self.entries.len()
    }

    pub fn is_empty(&self) -> bool {
        self.entries.is_empty()
    }

    /// By class only: desktop id, then `StartupWMClass` (case-insensitive),
    /// then squashed id, `StartupWMClass` or `Name`.
    pub fn by_class(&self, class: &str) -> Option<&Entry> {
        let c = class.to_lowercase();
        self.by_id
            .get(&c)
            .or_else(|| self.by_wm_class.get(&c))
            .or_else(|| self.by_squashed.get(&squash(class)))
            .map(|&i| &self.entries[i])
    }

    /// By class, else by one of the process' (normalized) names.
    pub fn lookup(&self, class: &str, procs: &[String]) -> Option<&Entry> {
        self.by_class(class).or_else(|| {
            procs
                .iter()
                .find_map(|p| self.by_exec.get(p))
                .map(|&i| &self.entries[i])
        })
    }
}

fn collect(dir: &Path, prefix: &str, depth: u8, out: &mut Vec<(String, PathBuf)>) {
    let Ok(rd) = std::fs::read_dir(dir) else {
        return;
    };
    for f in rd.flatten() {
        let path = f.path();
        let Some(name) = path.file_name().and_then(|n| n.to_str()) else {
            continue;
        };
        if path.is_dir() {
            if depth < 2 {
                collect(&path, &format!("{prefix}{name}-"), depth + 1, out);
            }
        } else if let Some(stem) = name.strip_suffix(".desktop") {
            out.push((format!("{prefix}{stem}"), path));
        }
    }
}

/// What a directory looked like: its resolved path (a Nix profile switch
/// points it elsewhere) and modification time (files added or removed).
fn stamp(dirs: &[PathBuf]) -> Vec<Option<(PathBuf, SystemTime)>> {
    dirs.iter()
        .map(|d| {
            let p = std::fs::canonicalize(d).ok()?;
            let m = std::fs::metadata(&p).ok()?.modified().ok()?;
            Some((p, m))
        })
        .collect()
}

/// The index plus a cheap change check: at most every `every`, the
/// directories' stamps are compared and everything is re-read on a difference.
pub struct Watched {
    dirs: Vec<PathBuf>,
    every: Duration,
    checked: Instant,
    stamp: Vec<Option<(PathBuf, SystemTime)>>,
    pub index: Index,
}

impl Watched {
    pub fn new(dirs: Vec<PathBuf>, every: Duration) -> Watched {
        let stamp = stamp(&dirs);
        let index = Index::scan(&dirs);
        Watched {
            dirs,
            every,
            checked: Instant::now(),
            stamp,
            index,
        }
    }

    /// Returns true if it re-read the files.
    pub fn refresh(&mut self) -> bool {
        if self.checked.elapsed() < self.every {
            return false;
        }
        self.checked = Instant::now();
        let s = stamp(&self.dirs);
        if s == self.stamp {
            return false;
        }
        self.stamp = s;
        self.index = Index::scan(&self.dirs);
        true
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    const VS: &str = "[Desktop Entry]\nName=Vintage Story\nExec=vintagestory %U\nCategories=Game;\nType=Application\n[Desktop Action x]\nName=Other\nCategories=Utility\n";

    #[test]
    fn parses_entry_group_only() {
        let e = parse("vintagestory", VS).unwrap();
        assert_eq!(e.name, "Vintage Story");
        assert!(e.game);
        assert_eq!(e.exec.as_deref(), Some("vintagestory"));
        assert_eq!(e.wm_class, None);
    }

    #[test]
    fn game_category_must_be_exact() {
        let e = parse("x", "[Desktop Entry]\nCategories=GameTool;Utility\n").unwrap();
        assert!(!e.game);
        let e = parse("x", "[Desktop Entry]\nCategories=Utility;Game\n").unwrap();
        assert!(e.game);
    }

    #[test]
    fn hidden_and_groupless_are_none() {
        assert!(parse("x", "[Desktop Entry]\nHidden=true\nName=X\n").is_none());
        assert!(parse("x", "Name=X\n").is_none());
    }

    #[test]
    fn name_defaults_to_id() {
        assert_eq!(parse("foo", "[Desktop Entry]\n").unwrap().name, "foo");
    }

    #[test]
    fn exec_name_cases() {
        assert_eq!(
            exec_name("/nix/store/abc/bin/foo --x").as_deref(),
            Some("foo")
        );
        assert_eq!(exec_name("\"/opt/My Game/run\" a").as_deref(), Some("run"));
        assert_eq!(exec_name("env A=1 B=2 bar %u").as_deref(), Some("bar"));
        assert_eq!(exec_name("/usr/bin/.Foo-wrapped").as_deref(), Some("foo"));
        assert_eq!(exec_name(""), None);
        assert_eq!(exec_name("env A=1"), None);
    }

    #[test]
    fn class_matches_squashed_id_or_name() {
        // Vintage Story: class "Vintage Story", file vintagestory.desktop.
        let mut e = entry("vintagestory", None, Some("vintagestory"));
        e.name = "Vintage Story".into();
        let mut f = entry("org.example.Other", None, None);
        f.name = "Some Game".into();
        let ix = Index::build(vec![e, f]);
        assert_eq!(ix.lookup("Vintage Story", &[]).unwrap().id, "vintagestory");
        assert_eq!(ix.lookup("some-game", &[]).unwrap().id, "org.example.Other");
        assert!(ix.lookup("Vintage", &[]).is_none());
        assert_eq!(squash("Vintage Story"), "vintagestory");
    }

    fn entry(id: &str, wm: Option<&str>, exec: Option<&str>) -> Entry {
        Entry {
            id: id.into(),
            name: id.into(),
            game: true,
            wm_class: wm.map(Into::into),
            exec: exec.map(Into::into),
        }
    }

    #[test]
    fn lookup_by_id_wm_class_then_exec() {
        let ix = Index::build(vec![
            entry("org.prismlauncher.PrismLauncher", None, None),
            entry("b", Some("Vintagestory"), None),
            entry("c", None, Some("factorio")),
        ]);
        assert_eq!(
            ix.lookup("org.PrismLauncher.prismlauncher", &[])
                .unwrap()
                .id,
            "org.prismlauncher.PrismLauncher"
        );
        assert_eq!(ix.lookup("vintagestory", &[]).unwrap().id, "b");
        assert_eq!(
            ix.lookup("Factorio-x", &["factorio".into()]).unwrap().id,
            "c"
        );
        assert!(ix.lookup("nope", &["nope".into()]).is_none());
        assert!(ix.by_class("factorio").is_none());
    }

    #[test]
    fn shared_or_generic_exec_never_matches() {
        let ix = Index::build(vec![
            entry("a", None, Some("steam")),
            entry("b", None, Some("run")),
            entry("c", None, Some("run")),
        ]);
        assert!(ix.lookup("x", &["steam".into()]).is_none());
        assert!(ix.lookup("x", &["run".into()]).is_none());
    }

    #[test]
    fn scan_first_dir_wins_and_subdirs_get_prefix() {
        let a = tempfile::tempdir().unwrap();
        let b = tempfile::tempdir().unwrap();
        fs::write(a.path().join("g.desktop"), "[Desktop Entry]\nName=Home\n").unwrap();
        fs::write(b.path().join("g.desktop"), "[Desktop Entry]\nName=Sys\n").unwrap();
        fs::write(b.path().join("h.desktop"), "[Desktop Entry]\nHidden=true\n").unwrap();
        fs::create_dir(b.path().join("kde")).unwrap();
        fs::write(b.path().join("kde/k.desktop"), "[Desktop Entry]\nName=K\n").unwrap();
        fs::write(b.path().join("notes.txt"), "x").unwrap();
        let ix = Index::scan(&[a.path().into(), b.path().into(), "/nonexistent".into()]);
        assert_eq!(ix.len(), 2);
        assert_eq!(ix.by_class("g").unwrap().name, "Home");
        assert_eq!(ix.by_class("kde-k").unwrap().name, "K");
    }

    #[test]
    fn dirs_order_and_defaults() {
        assert_eq!(
            dirs_from(None, Some("/h"), None),
            vec![
                PathBuf::from("/h/.local/share/applications"),
                "/usr/local/share/applications".into(),
                "/usr/share/applications".into()
            ]
        );
        assert_eq!(
            dirs_from(Some("/d"), Some("/h"), Some("/x::/y")),
            vec![
                PathBuf::from("/d/applications"),
                "/x/applications".into(),
                "/y/applications".into()
            ]
        );
    }

    #[test]
    fn watched_rescans_on_change_only_after_interval() {
        let d = tempfile::tempdir().unwrap();
        let mut w = Watched::new(vec![d.path().into()], Duration::ZERO);
        assert!(w.index.is_empty());
        assert!(!w.refresh(), "nothing changed");
        // Directory mtimes can be coarse; force a visible difference.
        fs::write(d.path().join("a.desktop"), "[Desktop Entry]\n").unwrap();
        let t = SystemTime::now() + Duration::from_secs(5);
        fs::File::open(d.path()).unwrap().set_modified(t).unwrap();
        assert!(w.refresh());
        assert_eq!(w.index.len(), 1);

        let mut slow = Watched::new(vec![d.path().into()], Duration::from_secs(3600));
        fs::write(d.path().join("b.desktop"), "[Desktop Entry]\n").unwrap();
        let t = SystemTime::now() + Duration::from_secs(10);
        fs::File::open(d.path()).unwrap().set_modified(t).unwrap();
        assert!(!slow.refresh());
    }
}

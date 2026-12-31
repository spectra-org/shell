//! `node.toml` and the registry of every node found in the node dirs.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::contract::ContractId;

/// Where a node runs.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Process {
    /// Linked into the daemon (Rust).
    Daemon,
    /// Its own process, any language; started from `exec`.
    Own,
    /// A QML node, loaded by the shell's qs from `qml`.
    Qs,
    /// Nothing to run: the node only ships views (view@1, 198).
    None,
}

/// What happens when a node fails.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Restart {
    /// Stays failed until a config reload.
    #[default]
    Never,
    /// Started again once, then failed.
    Once,
    /// Started again after 1, 2, 4 … 60 s, without end.
    Backoff,
}

/// A QML view a node ships (view@1, 198): a host loads it into a slot that
/// takes its kind.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct View {
    /// What a layout names; unique across nodes.
    pub id: String,
    /// The QML file, relative to the node's folder.
    pub file: PathBuf,
    /// The contracts its QML reads (each in the node's needs or provides).
    #[serde(default)]
    pub reads: Vec<ContractId>,
    /// The slot kinds it fits (`bar`, `popout`).
    pub fits: Vec<String>,
    /// The design extras it uses (`minimal`: `Spectra.Design.Minimal`).
    #[serde(default)]
    pub extras: Vec<String>,
    /// A file without extras, used under the other designs.
    #[serde(default)]
    pub fallback: Option<PathBuf>,
}

/// Lowercase letters, digits and `-`, not empty.
fn plain(s: &str) -> bool {
    !s.is_empty()
        && s.chars()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-')
}

impl View {
    fn check(&self, m: &Manifest) -> anyhow::Result<()> {
        let id = &self.id;
        anyhow::ensure!(plain(id), "view {id:?}: lowercase letters, digits, -");
        anyhow::ensure!(!self.fits.is_empty(), "view {id}: fits names no slot kind");
        for k in self.fits.iter().chain(&self.extras) {
            anyhow::ensure!(plain(k), "view {id}: {k:?}: lowercase letters, digits, -");
        }
        for c in &self.reads {
            anyhow::ensure!(
                m.needs.contains(c) || m.provides.contains(c),
                "view {id} reads {c}, which the node neither needs nor provides"
            );
        }
        Ok(())
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Manifest {
    pub name: String,
    #[serde(default)]
    pub provides: Vec<ContractId>,
    #[serde(default)]
    pub needs: Vec<ContractId>,
    pub process: Process,
    /// Start without a consumer (headless nodes, the roots of the graph).
    #[serde(default)]
    pub always: bool,
    #[serde(default)]
    pub restart: Restart,
    /// `process = "qs"`: the QML file, relative to the node's folder.
    #[serde(default)]
    pub qml: Option<PathBuf>,
    /// `process = "own"`: the program and its arguments; a relative program
    /// is in the node's folder.
    #[serde(default)]
    pub exec: Vec<String>,
    /// The part of config.toml config@1 shows this node, as a dotted path
    /// (`bar.audio`); default: its own name.
    #[serde(default)]
    pub config: Option<String>,
    /// The views it ships (view@1, 198).
    #[serde(default)]
    pub views: Vec<View>,
    /// The node's folder (filled in when loaded).
    #[serde(skip_deserializing)]
    pub dir: PathBuf,
}

impl Manifest {
    pub fn parse(text: &str, dir: &Path) -> anyhow::Result<Manifest> {
        let mut m: Manifest = toml::from_str(text)?;
        m.dir = dir.to_path_buf();
        anyhow::ensure!(
            plain(&m.name),
            "name {:?}: lowercase letters, digits, -",
            m.name
        );
        match m.process {
            Process::Qs if m.qml.is_none() => m.qml = Some("Node.qml".into()),
            Process::Own if m.exec.is_empty() => anyhow::bail!("process = \"own\" needs exec"),
            Process::None => {
                anyhow::ensure!(
                    m.provides.is_empty() && !m.always && m.qml.is_none() && m.exec.is_empty(),
                    "process = \"none\" runs nothing: no provides, always, qml or exec"
                );
            }
            _ => {}
        }
        let mut ids = std::collections::BTreeSet::new();
        for v in &m.views {
            v.check(&m)?;
            anyhow::ensure!(ids.insert(&v.id), "view {} twice", v.id);
        }
        Ok(m)
    }

    /// The QML entry's absolute path (qs nodes).
    pub fn qml_path(&self) -> Option<PathBuf> {
        self.qml.as_ref().map(|q| self.dir.join(q))
    }
}

/// Every node by name. The first dir wins a name, so a user's node can
/// replace a shipped one by sharing its name.
#[derive(Clone, Debug, Default)]
pub struct Registry {
    pub nodes: BTreeMap<String, Manifest>,
    /// Files that did not load, for the log and `spectra graph`.
    pub errors: Vec<String>,
}

impl Registry {
    /// `<dir>/<node>/node.toml` for each dir.
    pub fn load(dirs: &[PathBuf]) -> Registry {
        let mut r = Registry::default();
        for d in dirs {
            let Ok(rd) = std::fs::read_dir(d) else {
                continue;
            };
            let mut entries: Vec<_> = rd.flatten().map(|e| e.path()).collect();
            entries.sort();
            for dir in entries {
                let file = dir.join("node.toml");
                let Ok(text) = std::fs::read_to_string(&file) else {
                    continue;
                };
                match Manifest::parse(&text, &dir) {
                    Ok(m) => {
                        r.nodes.entry(m.name.clone()).or_insert(m);
                    }
                    Err(e) => r.errors.push(format!("{}: {e:#}", file.display())),
                }
            }
        }
        r
    }

    /// The nodes that provide `c`, by name.
    pub fn providers(&self, c: &ContractId) -> Vec<&str> {
        self.nodes
            .values()
            .filter(|m| m.provides.contains(c))
            .map(|m| m.name.as_str())
            .collect()
    }
}

/// The node dirs: `SPECTRA_NODES` (colon-separated) first, then the
/// package's `share/spectra/nodes` beside the binary.
pub fn dirs(env: Option<std::ffi::OsString>, exe: Option<&Path>) -> Vec<PathBuf> {
    let mut out: Vec<PathBuf> = env
        .map(|v| {
            std::env::split_paths(&v)
                .filter(|p| !p.as_os_str().is_empty())
                .collect()
        })
        .unwrap_or_default();
    if let Some(p) = exe
        .and_then(Path::parent)
        .and_then(Path::parent)
        .map(|prefix| prefix.join("share/spectra/nodes"))
        && p.is_dir()
    {
        out.push(p);
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    const NET: &str = r#"
name = "network"
provides = ["network@1"]
needs = ["radios@1", "config@1"]
process = "qs"
"#;

    #[test]
    fn parses_with_defaults() {
        let m = Manifest::parse(NET, Path::new("/n/network")).unwrap();
        assert_eq!(m.provides[0].to_string(), "network@1");
        assert_eq!(m.needs.len(), 2);
        assert_eq!((m.always, m.restart), (false, Restart::Never));
        assert_eq!(m.qml_path().unwrap(), Path::new("/n/network/Node.qml"));
    }

    #[test]
    fn rejects_bad_ones() {
        assert!(Manifest::parse("name = \"x\"\nprocess = \"own\"", Path::new("/")).is_err());
        assert!(Manifest::parse("name = \"X\"\nprocess = \"qs\"", Path::new("/")).is_err());
        assert!(
            Manifest::parse("name = \"x\"\nprocess = \"qs\"\nfoo = 1", Path::new("/")).is_err()
        );
        assert!(
            Manifest::parse(
                "name = \"x\"\nprocess = \"qs\"\nneeds = [\"x\"]",
                Path::new("/")
            )
            .is_err()
        );
    }

    const CLOCK: &str = r#"
name = "clock"
process = "none"
needs = ["config@1"]
[[views]]
id = "clock"
file = "Clock.qml"
reads = ["config@1"]
fits = ["bar"]
"#;

    #[test]
    fn parses_views() {
        let m = Manifest::parse(CLOCK, Path::new("/n/clock")).unwrap();
        assert_eq!(m.process, Process::None);
        assert_eq!(m.qml_path(), None);
        let v = &m.views[0];
        assert_eq!(
            (v.id.as_str(), v.fits.as_slice()),
            ("clock", ["bar".to_string()].as_slice())
        );
        assert_eq!(v.file, Path::new("Clock.qml"));
        assert!(v.extras.is_empty() && v.fallback.is_none());
    }

    #[test]
    fn rejects_bad_views() {
        let bad = |from: &str, to: &str| {
            let text = CLOCK.replace(from, to);
            Manifest::parse(&text, Path::new("/"))
                .err()
                .map(|e| e.to_string())
                .unwrap_or_else(|| panic!("accepted: {text}"))
        };
        assert!(bad("reads = [\"config@1\"]", "reads = [\"network@1\"]").contains("neither needs"));
        assert!(bad("fits = [\"bar\"]", "fits = []").contains("no slot kind"));
        assert!(bad("id = \"clock\"", "id = \"Clock\"").contains("lowercase"));
        assert!(
            bad("fits = [\"bar\"]", "fits = [\"bar\"]\nextras = [\"Min\"]").contains("lowercase")
        );
        assert!(
            bad(
                "fits = [\"bar\"]\n",
                "fits = [\"bar\"]\n[[views]]\nid = \"clock\"\nfile = \"B.qml\"\nfits = [\"bar\"]\n"
            )
            .contains("twice")
        );
        assert!(
            bad("process = \"none\"", "process = \"none\"\nalways = true").contains("runs nothing")
        );
        assert!(
            bad(
                "process = \"none\"",
                "process = \"none\"\nprovides = [\"a@1\"]"
            )
            .contains("runs nothing")
        );
        assert!(bad("fits = [\"bar\"]", "fits = [\"bar\"]\nsize = 1").contains("unknown field"));
    }

    #[test]
    fn the_first_dir_wins_a_name() {
        let t = tempfile::tempdir().unwrap();
        for (d, proc_) in [("a", "qs"), ("b", "daemon")] {
            let n = t.path().join(d).join("network");
            std::fs::create_dir_all(&n).unwrap();
            std::fs::write(
                n.join("node.toml"),
                NET.replace("\"qs\"", &format!("\"{proc_}\"")),
            )
            .unwrap();
        }
        let bad = t.path().join("b/broken");
        std::fs::create_dir_all(&bad).unwrap();
        std::fs::write(bad.join("node.toml"), "name = 1").unwrap();
        let r = Registry::load(&[t.path().join("a"), t.path().join("b")]);
        assert_eq!(r.nodes["network"].process, Process::Qs);
        assert_eq!(r.errors.len(), 1);
        let c = ContractId::parse("network@1").unwrap();
        assert_eq!(r.providers(&c), ["network"]);
    }

    #[test]
    fn dirs_from_env_then_package() {
        let d = dirs(Some("/a:/b".into()), None);
        assert_eq!(d, [PathBuf::from("/a"), PathBuf::from("/b")]);
        assert!(dirs(None, Some(Path::new("/nonexistent/bin/spectra"))).is_empty());
    }
}

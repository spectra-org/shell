//! What starts a process plugin: `[plugins.<name>] exec` or its folder's
//! `plugin.toml` (`kind = "process"` and a `[process]` table). Only the keys
//! tier 3 needs are read here; the rest of `plugin.toml` is the loader's.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use serde::Deserialize;

use crate::config::PluginEntry;

/// How to start one process plugin.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Launch {
    pub argv: Vec<String>,
    pub env: Vec<(String, String)>,
    pub on_demand: bool,
    /// The api `plugin.toml` asks for (checked again at `hello`).
    pub api: Option<(u32, u32)>,
    /// Where it comes from, for Settings.
    pub source: String,
}

#[derive(Deserialize)]
#[serde(untagged)]
enum Api {
    Int(u64),
    Str(String),
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct Process {
    exec: Option<String>,
    args: Vec<String>,
    env: BTreeMap<String, String>,
    on_demand: bool,
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct Manifest {
    kind: Option<String>,
    api: Option<Api>,
    process: Option<Process>,
}

/// The plugin's folder: `src` (`~/` expanded), else
/// `$XDG_CONFIG_HOME/spectra/plugins/<name>`.
pub fn folder(name: &str, e: &PluginEntry) -> PathBuf {
    let home = std::env::var_os("HOME")
        .map(PathBuf::from)
        .unwrap_or_default();
    match &e.src {
        Some(s) => match s.strip_prefix("~/") {
            Some(rest) => home.join(rest),
            None => PathBuf::from(s),
        },
        None => std::env::var_os("XDG_CONFIG_HOME")
            .map(PathBuf::from)
            .filter(|p| p.is_absolute())
            .unwrap_or_else(|| home.join(".config"))
            .join("spectra/plugins")
            .join(name),
    }
}

/// `None`: not a process plugin (a QML one, or nothing there). `Err`: a
/// process plugin that can't start, and why.
pub fn resolve(name: &str, e: &PluginEntry) -> Option<Result<Launch, String>> {
    let dir = folder(name, e);
    let file = dir.join("plugin.toml");
    let m: Manifest = match std::fs::read_to_string(&file) {
        Ok(t) => match toml::from_str(&t) {
            Ok(m) => m,
            Err(err) if e.exec.is_some() => {
                eprintln!("plugins: {}: {err}", file.display());
                Manifest::default()
            }
            Err(_) => return None,
        },
        Err(_) => Manifest::default(),
    };
    if e.exec.is_none() && m.kind.as_deref() != Some("process") {
        return None;
    }
    let p = m.process.unwrap_or_default();
    let (exec, source) = match (&e.exec, p.exec) {
        (Some(x), _) => (x.clone(), "config.toml [plugins]".to_string()),
        (None, Some(x)) => (x, file.display().to_string()),
        (None, None) => {
            return Some(Err(format!(
                "{}: kind = \"process\" without [process] exec",
                file.display()
            )));
        }
    };
    let api = match m.api {
        Some(Api::Int(n)) => u32::try_from(n).ok().map(|n| (n, 0)),
        Some(Api::Str(s)) => super::proto::parse_api(&serde_json::Value::String(s)),
        None => None,
    };
    let mut argv = vec![program(&dir, &exec)];
    argv.extend(if e.args.is_empty() {
        p.args
    } else {
        e.args.clone()
    });
    let mut env = p.env;
    env.extend(e.env.clone());
    Some(Ok(Launch {
        argv,
        env: env.into_iter().collect(),
        on_demand: e.on_demand || p.on_demand,
        api,
        source,
    }))
}

/// A path with a `/` that isn't absolute is the folder's; a bare name is
/// looked up in PATH.
fn program(dir: &Path, exec: &str) -> String {
    let rel = exec.contains('/') && !Path::new(exec).is_absolute();
    if rel {
        dir.join(exec).display().to_string()
    } else {
        exec.to_string()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn entry(src: &Path) -> PluginEntry {
        PluginEntry {
            src: Some(src.display().to_string()),
            ..Default::default()
        }
    }

    #[test]
    fn from_the_folder_and_from_config() {
        let d = tempfile::tempdir().unwrap();
        let mut e = entry(d.path());
        assert_eq!(resolve("vpn", &e), None, "no plugin.toml: not mine");
        std::fs::write(
            d.path().join("plugin.toml"),
            "name = \"vpn\"\nslots = [\"bar\"]\n",
        )
        .unwrap();
        assert_eq!(resolve("vpn", &e), None, "a QML plugin");
        std::fs::write(
            d.path().join("plugin.toml"),
            "kind = \"process\"\napi = \"1.0\"\n[process]\nexec = \"bin/vpn\"\nargs = [\"-v\"]\nenv = { A = \"1\" }\n",
        )
        .unwrap();
        let l = resolve("vpn", &e).unwrap().unwrap();
        assert_eq!(
            l.argv,
            [d.path().join("bin/vpn").display().to_string(), "-v".into()]
        );
        assert_eq!(l.env, [("A".to_string(), "1".to_string())]);
        assert_eq!(l.api, Some((1, 0)));
        assert!(!l.on_demand);
        e.exec = Some("/nix/store/x/bin/vpn".into());
        e.args = vec!["--follow".into()];
        e.on_demand = true;
        let l = resolve("vpn", &e).unwrap().unwrap();
        assert_eq!(l.argv, ["/nix/store/x/bin/vpn", "--follow"]);
        assert!(l.on_demand);
        assert_eq!(l.source, "config.toml [plugins]");
        std::fs::write(d.path().join("plugin.toml"), "kind = \"process\"\n").unwrap();
        assert!(resolve("vpn", &entry(d.path())).unwrap().is_err());
    }
}

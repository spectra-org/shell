//! A plugin's program as it runs: its fields (a folder's `[program]`, a
//! `[[bar.custom]]`, or `[plugins.<name>] exec` alone), the folder it runs
//! in and its environment. Every command it names is a shell line.

use std::path::{Path, PathBuf};

use serde_json::Value;
use spectra_core::model::{CustomMode, CustomModule};

use crate::config::PluginEntry;
use crate::manifest::Manifest;

#[derive(Clone, Debug, PartialEq)]
pub struct Program {
    pub cfg: CustomModule,
    /// The plugin's folder: its commands run there.
    pub dir: Option<PathBuf>,
    /// `[plugins.<name>.settings]`: `welcome`'s, and `SPECTRA_SETTINGS`.
    pub settings: Value,
    /// Where it comes from, for Settings.
    pub source: String,
}

/// One word for `sh`: quoted unless plainly safe; a leading `~` or `~/`
/// stays unquoted so the shell expands it, as typed in a terminal.
pub fn sh_word(w: &str) -> String {
    if w == "~" {
        return w.to_string();
    }
    if let Some(rest) = w.strip_prefix("~/") {
        return if rest.is_empty() {
            w.to_string()
        } else {
            format!("~/{}", sh_word(rest))
        };
    }
    let plain = !w.is_empty()
        && w.chars()
            .all(|c| c.is_ascii_alphanumeric() || "/._-+=:,@%".contains(c));
    if plain {
        w.to_string()
    } else {
        format!("'{}'", w.replace('\'', r"'\''"))
    }
}

impl Program {
    /// A `[[bar.custom]]`: no folder, no settings.
    pub fn inline(cfg: CustomModule) -> Program {
        Program {
            cfg,
            dir: None,
            settings: Value::Object(Default::default()),
            source: "config.toml [[bar.custom]]".into(),
        }
    }

    /// A command of this program as `sh -c` gets it: in its folder.
    pub fn line(&self, cmd: &str) -> String {
        match &self.dir {
            Some(d) => format!("cd {} && {cmd}", sh_word(&d.display().to_string())),
            None => cmd.to_string(),
        }
    }

    /// What every command of it gets besides the spawner's own.
    pub fn env(&self) -> Vec<(String, String)> {
        let mut env: Vec<(String, String)> = self.cfg.env.clone().into_iter().collect();
        env.push(("SPECTRA_PLUGIN".into(), self.cfg.name.clone()));
        env.push(("SPECTRA_SETTINGS".into(), self.settings.to_string()));
        env
    }

    /// Settings' one line on what it runs.
    pub fn describe(&self) -> String {
        let m = &self.cfg;
        match m.mode {
            CustomMode::Stream => format!("{} · stream", m.exec),
            CustomMode::Running => format!(
                "{} · running{}",
                m.exec,
                if m.on_demand { " · on demand" } else { "" }
            ),
            CustomMode::Interval => format!("{} · every {} s", m.exec, m.interval),
        }
    }
}

/// A `[plugins.<name>]`'s program: the folder's `[program]` with the
/// config's `exec`, `args`, `env` and `on_demand` over it, or the config's
/// `exec` alone (a running program). `None`: it has none. `dir`: the folder
/// (with its `plugin.toml`), `None` without one.
pub fn resolve(
    name: &str,
    e: &PluginEntry,
    m: Option<&Manifest>,
    dir: Option<&Path>,
) -> Option<Program> {
    let mut cfg = match (m.and_then(|m| m.program.clone()), &e.exec) {
        (Some(p), _) => p,
        (None, Some(_)) => CustomModule {
            mode: CustomMode::Running,
            ..Default::default()
        },
        (None, None) => return None,
    };
    cfg.name = name.to_string();
    let mut source = dir.map_or_else(
        || "config.toml [plugins]".to_string(),
        |d| d.join("plugin.toml").display().to_string(),
    );
    if let Some(x) = &e.exec {
        cfg.exec = x.clone();
        source = "config.toml [plugins]".into();
    }
    for a in &e.args {
        cfg.exec = format!("{} {}", cfg.exec, sh_word(a));
    }
    cfg.env.extend(e.env.clone());
    cfg.on_demand |= e.on_demand;
    Some(Program {
        cfg,
        dir: dir.map(Path::to_path_buf),
        settings: serde_json::to_value(&e.settings).unwrap_or_default(),
        source,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn manifest(t: &str) -> Manifest {
        Manifest::parse(t, "p").unwrap()
    }

    #[test]
    fn a_folders_program_runs_in_its_folder() {
        let m = manifest(
            "name = \"p\"\nversion = \"1\"\napi = 1\n[program]\nexec = \"./p status\"\nenv = { A = \"1\" }\n",
        );
        let e = PluginEntry {
            settings: [("root".to_string(), serde_json::json!("~/x"))].into(),
            ..Default::default()
        };
        let p = resolve("p", &e, Some(&m), Some(Path::new("/s/my plugins/p"))).unwrap();
        assert_eq!(p.line(&p.cfg.exec), "cd '/s/my plugins/p' && ./p status");
        let env = p.env();
        assert!(env.contains(&("A".into(), "1".into())));
        assert!(env.contains(&("SPECTRA_PLUGIN".into(), "p".into())));
        assert!(env.contains(&("SPECTRA_SETTINGS".into(), r#"{"root":"~/x"}"#.into())));
        assert!(p.source.ends_with("/p/plugin.toml"));
    }

    #[test]
    fn the_config_wins_and_exec_alone_runs() {
        let m = manifest(
            "name = \"p\"\nversion = \"1\"\napi = 1\n[program]\nexec = \"./p\"\nmode = \"running\"\n",
        );
        let e = PluginEntry {
            exec: Some("/nix/store/x/bin/p".into()),
            args: vec!["--follow".into(), "it's".into()],
            on_demand: true,
            ..Default::default()
        };
        let p = resolve("p", &e, Some(&m), Some(Path::new("/s/p"))).unwrap();
        assert_eq!(p.cfg.exec, r"/nix/store/x/bin/p --follow 'it'\''s'");
        let home = PluginEntry {
            exec: Some("~/bin/p".into()),
            args: vec![
                "~".into(),
                "~/notes".into(),
                "~/my notes".into(),
                "a~/b".into(),
            ],
            ..Default::default()
        };
        let h = resolve("h", &home, None, None).unwrap();
        assert_eq!(h.cfg.exec, r"~/bin/p ~ ~/notes ~/'my notes' 'a~/b'");
        assert!(p.cfg.on_demand && p.cfg.mode == CustomMode::Running);
        assert_eq!(p.source, "config.toml [plugins]");
        let alone = resolve("q", &e, None, None).unwrap();
        assert_eq!(alone.cfg.mode, CustomMode::Running);
        assert_eq!(alone.line(&alone.cfg.exec), alone.cfg.exec);
        assert_eq!(resolve("q", &PluginEntry::default(), None, None), None);
        let look = manifest("name = \"p\"\nversion = \"1\"\napi = 1\n[look]\nbar = \"B.qml\"\n");
        assert_eq!(
            resolve("p", &PluginEntry::default(), Some(&look), None),
            None
        );
    }
}

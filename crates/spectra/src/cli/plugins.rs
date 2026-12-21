//! `spectra plugin list | restart <name> | check <dir>` (184).

use std::path::Path;

use clap::Subcommand;
use spectra_core::model::{Health, PluginsInfo};

use super::{connect, next_state, send};

#[derive(Subcommand)]
pub enum PluginCmd {
    /// Every plugin: its kind, health and why (Settings › Plugins shows the same).
    List {
        #[arg(long)]
        json: bool,
    },
    /// Start a plugin again now, its tries reset.
    Restart { name: String },
    /// Check a QML plugin folder without a daemon: its plugin.toml, slot
    /// files and the import lint (the Nix check runs this).
    Check {
        dir: std::path::PathBuf,
        /// Skip the import lint (as `unsafe_imports = true`).
        #[arg(long)]
        unsafe_imports: bool,
    },
}

pub async fn run(path: &Path, cmd: PluginCmd) -> anyhow::Result<()> {
    match cmd {
        PluginCmd::Check {
            dir,
            unsafe_imports,
        } => check(&dir, unsafe_imports),
        PluginCmd::Restart { name } => {
            send(
                path,
                serde_json::json!({"type":"plugin","op":"restart","name":name}),
            )
            .await
        }
        PluginCmd::List { json } => {
            let (mut lines, _w) = connect(path).await?;
            let state: serde_json::Value = serde_json::from_str(&next_state(&mut lines).await?)?;
            if json {
                println!("{}", state["plugins"]);
                return Ok(());
            }
            let info: PluginsInfo = serde_json::from_value(state["plugins"].clone())?;
            print!("{}", format(&info));
            Ok(())
        }
    }
}

fn word(h: Health) -> &'static str {
    match h {
        Health::Off => "off (placed nowhere)",
        Health::Starting => "starting",
        Health::Running => "running",
        Health::BackingOff => "backing off",
        Health::Stopped => "stopped",
        Health::Incompatible => "not loaded",
    }
}

fn format(info: &PluginsInfo) -> String {
    if info.list.is_empty() {
        return "no plugins: [[bar.custom]] and [plugins.<name>] add them\n".into();
    }
    let mut out = String::new();
    for p in &info.list {
        let kind = serde_json::to_value(p.kind).unwrap_or_default();
        out += &format!(
            "{}\t{}\t{}",
            p.name,
            kind.as_str().unwrap_or(""),
            word(p.health)
        );
        if let Some(s) = p.retry_s {
            out += &format!(" (try {}/{} in {s} s)", p.tries, p.max_tries);
        }
        if !p.reason.is_empty() {
            out += &format!("\t{}", p.reason);
        }
        out += "\n";
    }
    out
}

/// `spectra plugin check <dir>`: the name is the folder's own (`plugin.toml`).
pub fn check(dir: &Path, unsafe_imports: bool) -> anyhow::Result<()> {
    use spectra_plugins::qml::{check, lint, manifest::Manifest};
    let text = std::fs::read_to_string(dir.join("plugin.toml"))
        .map_err(|e| anyhow::anyhow!("{}: {e}", dir.join("plugin.toml").display()))?;
    #[derive(serde::Deserialize, Default)]
    #[serde(default)]
    struct Head {
        name: String,
        kind: String,
    }
    let Head { name, kind } = toml::from_str::<Head>(&text).unwrap_or_default();
    // A process plugin: what starts it (`[process] exec`); the rest is
    // checked at its `hello`.
    if kind == "process" {
        let e = spectra_plugins::PluginEntry {
            src: Some(dir.display().to_string()),
            ..Default::default()
        };
        if let Some(Err(why)) = spectra_plugins::process::launch::resolve(&name, &e) {
            anyhow::bail!(why);
        }
        println!("{name}: a process plugin: ok");
        return Ok(());
    }
    let m = Manifest::parse(&text, &name).map_err(|p| anyhow::anyhow!("{}", p.reason))?;
    let entry = spectra_plugins::PluginEntry {
        unsafe_imports: true,
        ..Default::default()
    };
    check(&m, dir, &entry, 0).map_err(|p| anyhow::anyhow!("{}", p.reason))?;
    let found = if unsafe_imports {
        vec![]
    } else {
        lint::check(dir)
    };
    for f in &found {
        eprintln!("{}: {f}", dir.display());
    }
    if !found.is_empty() {
        anyhow::bail!(
            "{} refused import(s); unsafe_imports = true allows them",
            found.len()
        );
    }
    println!("{} {}: ok", m.name, m.version);
    Ok(())
}
#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::PluginStatus;

    #[test]
    fn lists_health_and_why() {
        let info = PluginsInfo {
            list: vec![PluginStatus {
                name: "mail".into(),
                health: Health::Stopped,
                reason: "exit 127".into(),
                ..Default::default()
            }],
            ..Default::default()
        };
        assert_eq!(format(&info), "mail\tcommand\tstopped\texit 127\n");
        assert!(format(&PluginsInfo::default()).starts_with("no plugins"));
    }

    #[test]
    fn checks_a_process_plugin_by_what_starts_it() {
        let d = tempfile::tempdir().unwrap();
        let toml = d.path().join("plugin.toml");
        std::fs::write(&toml, "name = \"vpn\"\nkind = \"process\"\n").unwrap();
        let e = check(d.path(), false).unwrap_err().to_string();
        assert!(e.contains("without [process] exec"), "{e}");
        std::fs::write(
            &toml,
            "name = \"vpn\"\nkind = \"process\"\n[process]\nexec = \"bin/vpn\"\n",
        )
        .unwrap();
        check(d.path(), false).unwrap();
    }
}

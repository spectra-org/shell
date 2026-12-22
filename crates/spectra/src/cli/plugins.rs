//! `spectra plugin list | restart <name> | run <name> <id> | check <dir> | schema` (184, 185).

use std::path::Path;

use clap::Subcommand;
use spectra_core::model::{Health, PluginsInfo};

use super::{connect, next_state, send};

#[derive(Subcommand)]
pub enum PluginCmd {
    /// Every plugin: what it has (program, look), its health and why (Settings › Plugins shows the same).
    List {
        #[arg(long)]
        json: bool,
    },
    /// Start a plugin again now, its tries reset.
    Restart { name: String },
    /// Run one of a plugin's launcher commands (as its keybind
    /// `spectra:plugin:<name>:<id>` does).
    Run { name: String, id: String },
    /// Check a QML plugin folder without a daemon: its plugin.toml, slot
    /// files and the import lint (the Nix check runs this).
    Check {
        dir: std::path::PathBuf,
        /// Skip the import lint (as `unsafe_imports = true`).
        #[arg(long)]
        unsafe_imports: bool,
        /// The config's `[plugins.<name>.settings]` as JSON: checked against
        /// the declared settings (a refused value fails, an undeclared key warns).
        #[arg(long)]
        settings: Option<String>,
    },
    /// The process plugin protocol's messages, both directions, as JSON
    /// Schema (docs/plugins/protocol.md; the docs site's reference).
    Schema,
}

pub async fn run(path: &Path, cmd: PluginCmd) -> anyhow::Result<()> {
    match cmd {
        PluginCmd::Check {
            dir,
            unsafe_imports,
            settings,
        } => check(&dir, unsafe_imports, settings.as_deref()),
        PluginCmd::Schema => schema(),
        PluginCmd::Run { name, id } => {
            send(
                path,
                serde_json::json!({"type":"plugin","op":"command","name":name,"text":id}),
            )
            .await
        }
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

/// The process protocol's messages as JSON Schema; needs no daemon.
pub fn schema() -> anyhow::Result<()> {
    println!(
        "{}",
        serde_json::to_string_pretty(&spectra_plugins::process::wire::schema())?
    );
    Ok(())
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

/// What it has: `program`, `look` or `program+look`.
fn parts(p: &spectra_core::model::PluginStatus) -> &'static str {
    match (p.program.is_some(), p.look) {
        (true, true) => "program+look",
        (false, true) => "look",
        _ => "program",
    }
}

fn format(info: &PluginsInfo) -> String {
    if info.list.is_empty() {
        return "no plugins: [[bar.custom]] and [plugins.<name>] add them\n".into();
    }
    let mut out = String::new();
    for p in &info.list {
        out += &format!("{}\t{}\t{}", p.name, parts(p), word(p.health));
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

/// A program named by a path (`./x`, `/x`: the line's first word) must be
/// there and executable; a bare name (PATH) or a `~/` path (the home, which
/// a Nix build has not) is looked up when it starts.
fn program_runs(dir: &Path, line: &str) -> anyhow::Result<()> {
    use std::os::unix::fs::PermissionsExt;
    let first = line.split_whitespace().next().unwrap_or_default();
    let first = first.trim_matches(|c| c == '\'' || c == '"');
    if !first.contains('/') || first.starts_with('~') {
        return Ok(());
    }
    let path = dir.join(first);
    match std::fs::metadata(&path) {
        Ok(m) if m.is_file() && m.permissions().mode() & 0o111 != 0 => Ok(()),
        Ok(_) => anyhow::bail!("{first}: not an executable file"),
        Err(e) => anyhow::bail!("{first}: {e}"),
    }
}

/// The config's values against the declared settings: refused values fail
/// (a Nix build stops there), undeclared keys only warn.
fn check_settings(m: &spectra_plugins::manifest::Manifest, json: &str) -> anyhow::Result<()> {
    let given: std::collections::BTreeMap<String, serde_json::Value> =
        serde_json::from_str(json).map_err(|e| anyhow::anyhow!("--settings: {e}"))?;
    let a = spectra_plugins::settings::apply(&m.settings, &given);
    for k in &a.undeclared {
        eprintln!("warning: settings.{k} is not declared in plugin.toml (passed on as it is)");
    }
    if !a.errors.is_empty() {
        anyhow::bail!("settings: {}", a.errors.join("; "));
    }
    Ok(())
}

/// `spectra plugin check <dir>`: the name is the folder's own (`plugin.toml`):
/// the manifest, the program's command, the look's files and imports.
pub fn check(dir: &Path, unsafe_imports: bool, settings: Option<&str>) -> anyhow::Result<()> {
    use spectra_plugins::manifest::Manifest;
    use spectra_plugins::qml::{check, lint};
    let text = std::fs::read_to_string(dir.join("plugin.toml"))
        .map_err(|e| anyhow::anyhow!("{}: {e}", dir.join("plugin.toml").display()))?;
    #[derive(serde::Deserialize, Default)]
    #[serde(default)]
    struct Head {
        name: String,
    }
    let Head { name } = toml::from_str::<Head>(&text).unwrap_or_default();
    let m = Manifest::parse(&text, &name).map_err(|p| anyhow::anyhow!("{}", p.reason))?;
    if let Some(p) = &m.program {
        program_runs(dir, &p.exec)?;
    }
    if let Some(json) = settings {
        check_settings(&m, json)?;
    }
    if !m.look.is_empty() {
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
    }
    let has = match (&m.program, m.look.is_empty()) {
        (Some(_), false) => "a program and a look",
        (Some(_), true) => "a program",
        _ => "a look",
    };
    println!("{} {}: {has}: ok", m.name, m.version);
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
        assert_eq!(format(&info), "mail\tprogram\tstopped\texit 127\n");
        assert!(format(&PluginsInfo::default()).starts_with("no plugins"));
    }

    #[test]
    fn checks_the_settings_against_what_it_declares() {
        let d = tempfile::tempdir().unwrap();
        std::fs::write(
            d.path().join("plugin.toml"),
            "name = \"c\"\nversion = \"1\"\napi = 1\n[program]\nexec = \"date\"\n\
             [settings.wait]\ntype = \"number\"\nmax = 10\ndefault = 1\n",
        )
        .unwrap();
        check(d.path(), false, Some(r#"{"wait": 5, "other": 1}"#)).unwrap();
        let e = check(d.path(), false, Some(r#"{"wait": 50}"#))
            .unwrap_err()
            .to_string();
        assert_eq!(e, "settings: wait: above 10");
    }

    #[test]
    fn checks_a_program_by_what_starts_it() {
        let d = tempfile::tempdir().unwrap();
        let toml = d.path().join("plugin.toml");
        std::fs::write(
            &toml,
            "name = \"vpn\"\nversion = \"1\"\napi = 1\nkind = \"process\"\n",
        )
        .unwrap();
        let e = check(d.path(), false, None).unwrap_err().to_string();
        assert!(e.contains("replace kind"), "{e}");
        std::fs::write(
            &toml,
            "name = \"vpn\"\nversion = \"1\"\napi = 1\n[program]\nexec = \"./bin/vpn --x\"\nmode = \"running\"\n",
        )
        .unwrap();
        let e = check(d.path(), false, None).unwrap_err().to_string();
        assert!(e.contains("bin/vpn"), "{e}");
        let bin = d.path().join("bin/vpn");
        std::fs::create_dir(d.path().join("bin")).unwrap();
        std::fs::write(&bin, "#!/bin/sh\n").unwrap();
        let e = check(d.path(), false, None).unwrap_err().to_string();
        assert!(e.contains("not an executable"), "{e}");
        use std::os::unix::fs::PermissionsExt;
        std::fs::set_permissions(&bin, std::fs::Permissions::from_mode(0o755)).unwrap();
        check(d.path(), false, None).unwrap();
        std::fs::write(
            &toml,
            "name = \"vpn\"\nversion = \"1\"\napi = 1\n[program]\nexec = \"df -h\"\n",
        )
        .unwrap();
        check(d.path(), false, None).unwrap();
        // The home's, not the folder's: like a PATH name, found when it starts.
        std::fs::write(
            &toml,
            "name = \"vpn\"\nversion = \"1\"\napi = 1\n[program]\nexec = \"~/bin/vpn --x\"\n",
        )
        .unwrap();
        check(d.path(), false, None).unwrap();
    }
}

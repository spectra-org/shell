//! `spectra plugin list | restart <name>` (184).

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
}

pub async fn run(path: &Path, cmd: PluginCmd) -> anyhow::Result<()> {
    match cmd {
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
}

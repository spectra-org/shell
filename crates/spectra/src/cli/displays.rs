//! `spectra displays …` (182): list, presets, keep or go back, the main
//! monitor, profiles, exports.

use std::path::Path;

use clap::Subcommand;
use serde_json::json;
use spectra_core::model::{DisplaysInfo, MainFrom, OutputInfo};

use super::{connect, next_state, send};

#[derive(Subcommand)]
pub enum DisplaysCmd {
    /// The monitors, numbered as on the map; the default.
    List,
    /// Try every monitor on, side by side (keep within the countdown).
    Extend,
    /// Try every monitor showing the main one.
    Mirror,
    /// Try only this monitor on (a number, connector, `serial:` or `desc:`).
    Only { monitor: String },
    /// Keep the layout being tried (or save the running one for this set).
    Keep,
    /// Go back to the layout from before the try.
    Revert,
    /// Show each monitor's number on it.
    Identify,
    /// This set's main monitor (overrides `[monitors] main`); --config
    /// goes back to the config's.
    Main {
        monitor: Option<String>,
        #[arg(long, conflicts_with = "monitor")]
        config: bool,
    },
    /// Forget a saved layout by name or key, or all.
    Forget { which: String },
    /// The running layout for your own config: `lua` or `nix`.
    Export {
        #[arg(value_parser = ["lua", "nix"])]
        how: String,
    },
    /// The line hyprland.lua needs to load kept layouts.
    IncludeLine,
}

async fn info(path: &Path) -> anyhow::Result<DisplaysInfo> {
    let (mut lines, _w) = connect(path).await?;
    let state: serde_json::Value = serde_json::from_str(&next_state(&mut lines).await?)?;
    Ok(serde_json::from_value(state["displays"].clone())?)
}

/// A monitor named by its map number, connector or identity.
fn find<'a>(info: &'a DisplaysInfo, spec: &str) -> anyhow::Result<&'a OutputInfo> {
    info.outputs
        .iter()
        .find(|o| o.number.to_string() == spec || o.output.name() == spec || o.key == spec)
        .ok_or_else(|| anyhow::anyhow!("no monitor {spec:?} (spectra displays list)"))
}

const TRY: &str = "trying it: `spectra displays keep` keeps it, else it goes back";

pub async fn run(path: &Path, cmd: Option<DisplaysCmd>) -> anyhow::Result<()> {
    let msg = match cmd.unwrap_or(DisplaysCmd::List) {
        DisplaysCmd::List => {
            print!("{}", format(&info(path).await?));
            return Ok(());
        }
        DisplaysCmd::Export { how } => {
            let i = info(path).await?;
            println!(
                "{}",
                if how == "nix" {
                    i.export_nix
                } else {
                    i.export_lua
                }
            );
            return Ok(());
        }
        DisplaysCmd::IncludeLine => {
            println!("{}", info(path).await?.include_line);
            return Ok(());
        }
        DisplaysCmd::Extend => json!({"type": "displays_preset", "preset": "extend"}),
        DisplaysCmd::Mirror => json!({"type": "displays_preset", "preset": "mirror"}),
        DisplaysCmd::Only { monitor } => {
            let i = info(path).await?;
            let o = find(&i, &monitor)?;
            json!({"type": "displays_preset", "preset": "only", "output": o.output.name()})
        }
        DisplaysCmd::Keep => json!({"type": "displays_keep"}),
        DisplaysCmd::Revert => json!({"type": "displays_revert"}),
        DisplaysCmd::Identify => json!({"type": "displays_identify"}),
        DisplaysCmd::Main { monitor, config } => {
            let output = match (monitor, config) {
                (Some(m), _) => Some(find(&info(path).await?, &m)?.output.name().to_string()),
                (None, true) => None,
                (None, false) => anyhow::bail!("name a monitor, or --config"),
            };
            json!({"type": "displays_main", "output": output})
        }
        DisplaysCmd::Forget { which } => json!({"type": "displays_forget", "profile": which}),
    };
    let tries = msg["type"] == "displays_preset";
    send(path, msg).await?;
    if tries {
        eprintln!("{TRY}");
    }
    Ok(())
}

/// One line per monitor: `1 DP-1  Model  3440x1440@144 at 0,0  100 %  main`.
fn format(i: &DisplaysInfo) -> String {
    let mut out = String::new();
    if !i.enable {
        out.push_str("display changes are off ([displays] enable)\n");
    }
    let mut outs: Vec<&OutputInfo> = i.outputs.iter().collect();
    outs.sort_by_key(|o| o.number);
    for o in outs {
        let s = &o.output.now;
        let model = if o.output.model.is_empty() {
            "?"
        } else {
            &o.output.model
        };
        let mut line = format!("{} {}  {model}  ", o.number, s.output);
        if !s.enabled {
            line.push_str("off");
        } else {
            line.push_str(&format!(
                "{}x{}@{} at {},{}  {} %",
                s.mode.width,
                s.mode.height,
                s.mode.refresh.round(),
                s.x,
                s.y,
                (s.scale * 100.0).round()
            ));
            if let Some(m) = &s.mirror {
                line.push_str(&format!("  mirrors {m}"));
            }
        }
        if o.main {
            line.push_str(match i.main_from {
                MainFrom::Page => "  main (set here)",
                _ => "  main",
            });
        }
        out.push_str(&line);
        out.push('\n');
    }
    match &i.profile {
        Some(p) => out.push_str(&format!("saved layout: {p}\n")),
        None => out.push_str("no saved layout for these monitors\n"),
    }
    if i.trying.is_some() {
        out.push_str("a layout is being tried: spectra displays keep|revert\n");
    }
    if i.loaded == Some(false) {
        out.push_str(&format!(
            "hyprland.lua does not load kept layouts; add after your monitor rules:\n  {}\n",
            i.include_line
        ));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{Output, OutputSetting, VideoMode};

    #[test]
    fn lists_by_number_with_the_main_one() {
        let o = |n: u32, name: &str, x: i32, main: bool| OutputInfo {
            output: Output {
                model: "U34".into(),
                now: OutputSetting {
                    output: name.into(),
                    mode: VideoMode {
                        width: 3440,
                        height: 1440,
                        refresh: 143.97,
                    },
                    x,
                    ..OutputSetting::default()
                },
                ..Output::default()
            },
            key: name.into(),
            number: n,
            main,
            panel: false,
        };
        let i = DisplaysInfo {
            enable: true,
            outputs: vec![o(2, "DP-1", 0, true), o(1, "DP-2", -3440, false)],
            loaded: Some(false),
            include_line: "pcall(dofile, …)".into(),
            ..DisplaysInfo::default()
        };
        assert_eq!(
            format(&i),
            "1 DP-2  U34  3440x1440@144 at -3440,0  100 %\n\
             2 DP-1  U34  3440x1440@144 at 0,0  100 %  main\n\
             no saved layout for these monitors\n\
             hyprland.lua does not load kept layouts; add after your monitor rules:\n  pcall(dofile, …)\n"
        );
        assert_eq!(find(&i, "1").unwrap().output.name(), "DP-2");
        assert!(find(&i, "HDMI-A-1").is_err());
    }
}

//! `spectra monitors layouts [--forget <name|all>]` (166 DK2).

use std::path::Path;

use clap::Subcommand;
use spectra_core::model::LayoutsInfo;

use super::{connect, next_state, send};

#[derive(Subcommand)]
pub enum MonitorsCmd {
    /// The remembered dock layouts (one per set of monitors), the current
    /// set marked with *; --forget drops one by name or key, or all.
    Layouts {
        #[arg(long, value_name = "NAME|KEY|all")]
        forget: Option<String>,
    },
}

pub async fn run(path: &Path, cmd: MonitorsCmd) -> anyhow::Result<()> {
    match cmd {
        MonitorsCmd::Layouts {
            forget: Some(which),
        } => {
            send(
                path,
                serde_json::json!({"type":"layout_forget","layout":which}),
            )
            .await
        }
        MonitorsCmd::Layouts { forget: None } => {
            let (mut lines, _w) = connect(path).await?;
            let state: serde_json::Value = serde_json::from_str(&next_state(&mut lines).await?)?;
            let info: LayoutsInfo = serde_json::from_value(state["layouts"].clone())?;
            print!("{}", format(&info));
            Ok(())
        }
    }
}

/// One line per layout: `* name  (n workspaces)  key`.
fn format(info: &LayoutsInfo) -> String {
    let mut out = String::new();
    if !info.enable {
        out.push_str(
            "layouts are off ([monitors] layouts; on by default once a laptop panel is seen)\n",
        );
    }
    for l in &info.saved {
        let mark = if l.current { "*" } else { " " };
        out.push_str(&format!(
            "{mark} {}  ({} workspaces)  {}\n",
            l.name, l.workspaces, l.key
        ));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::LayoutSummary;

    #[test]
    fn lists_the_current_set_first_marked() {
        let info = LayoutsInfo {
            enable: true,
            saved: vec![LayoutSummary {
                name: "DELL U2723QE".into(),
                key: "desc:BOE + serial:CN0X1".into(),
                workspaces: 4,
                current: true,
            }],
            ..LayoutsInfo::default()
        };
        assert_eq!(
            format(&info),
            "* DELL U2723QE  (4 workspaces)  desc:BOE + serial:CN0X1\n"
        );
        assert!(format(&LayoutsInfo::default()).starts_with("layouts are off"));
    }
}

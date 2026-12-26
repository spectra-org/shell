//! `spectra graph` (196): the router's nodes, contracts and absent needs;
//! `spectra graph watch <contract>` follows one contract's messages.

use std::path::Path;

use clap::Subcommand;
use spectra_core::rt::io::{AsyncWriteExt, NextLine};

#[derive(Subcommand)]
pub enum GraphCmd {
    /// Print one contract's snapshot, patches, events, commands and absent as they
    /// come (JSON lines), until interrupted. Starts nothing: a contract
    /// nobody needs shows absent.
    Watch { contract: String },
}

pub async fn run(path: &Path, cmd: Option<GraphCmd>, json: bool) -> anyhow::Result<()> {
    let (mut lines, mut w) = super::connect(path).await?;
    let first = match &cmd {
        None => serde_json::json!({"type": "graph"}),
        Some(GraphCmd::Watch { contract }) => {
            spectra_router::ContractId::parse(contract)?;
            serde_json::json!({"type": "subscribe", "contract": contract})
        }
    };
    w.write_all(format!("{{\"type\":\"router\"}}\n{first}\n").as_bytes())
        .await?;
    w.flush().await?;
    while let Some(l) = lines.next_line().await? {
        let Ok(out) = serde_json::from_str::<spectra_router::Out>(&l) else {
            // v1 lines sent before `router` took effect.
            continue;
        };
        match (&cmd, out) {
            (None, spectra_router::Out::Graph { graph }) => {
                if json {
                    println!("{}", serde_json::to_string_pretty(&graph)?);
                } else {
                    print!("{}", graph.text());
                }
                return Ok(());
            }
            (_, spectra_router::Out::Error { message }) => anyhow::bail!("{message}"),
            (Some(_), _) => println!("{l}"),
            _ => {}
        }
    }
    anyhow::bail!("daemon closed connection")
}

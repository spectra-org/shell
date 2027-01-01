//! The daemon connection the command groups share, and the two commands that
//! are nothing but it (`status`, `mode`).

use std::path::Path;
use std::time::Duration;

use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::time::timeout;

pub(crate) type Lines = spectra_core::rt::io::Lines<BufReader<UnixStream>>;

/// Connects and checks the hello line.
pub(crate) async fn connect(path: &Path) -> anyhow::Result<(Lines, UnixStream)> {
    let stream = match UnixStream::connect(path).await {
        Ok(s) => s,
        Err(_) => anyhow::bail!("spectra daemon not running"),
    };
    let (r, w) = (stream.clone(), stream);
    let mut lines = BufReader::new(r).lines();
    let hello = lines
        .next_line()
        .await?
        .ok_or_else(|| anyhow::anyhow!("daemon closed connection"))?;
    let v: serde_json::Value = serde_json::from_str(&hello)?;
    let version = v["version"].as_u64().unwrap_or(0);
    if version != spectra_core::protocol::PROTOCOL_VERSION as u64 {
        anyhow::bail!(
            "protocol mismatch (daemon v{version}, cli v{})",
            spectra_core::protocol::PROTOCOL_VERSION
        );
    }
    Ok((lines, w))
}

pub(crate) async fn next_state(lines: &mut Lines) -> anyhow::Result<String> {
    while let Some(l) = lines.next_line().await? {
        if l.contains(r#""type":"state""#) {
            return Ok(l);
        }
    }
    anyhow::bail!("daemon closed connection")
}

/// Sends one fire-and-forget message after the initial state.
pub(crate) async fn send(path: &Path, msg: serde_json::Value) -> anyhow::Result<()> {
    let (mut lines, mut w) = connect(path).await?;
    next_state(&mut lines).await?;
    w.write_all(format!("{msg}\n").as_bytes()).await?;
    w.flush().await?;
    Ok(())
}

pub async fn status(path: &Path) -> anyhow::Result<()> {
    let (mut lines, _w) = connect(path).await?;
    println!("{}", next_state(&mut lines).await?);
    Ok(())
}

pub async fn mode(path: &Path, mode: &str, setting: &str) -> anyhow::Result<()> {
    let (mut lines, mut w) = connect(path).await?;
    // Consume the initial state so the next one reflects our request.
    next_state(&mut lines).await?;
    let msg = serde_json::json!({"type":"mode","mode":mode,"setting":setting});
    w.write_all(format!("{msg}\n").as_bytes()).await?;
    let _ = timeout(Duration::from_secs(1), next_state(&mut lines)).await;
    Ok(())
}

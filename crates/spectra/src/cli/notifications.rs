//! `spectra history|clear|delete|dnd`.

use std::path::Path;
use std::time::Duration;

use clap::ValueEnum;
use spectra_core::model::{DndChange, Notif};
use spectra_core::rt::io::{AsyncWriteExt, NextLine};
use spectra_core::rt::time::timeout;

use super::{connect, next_state, send};

#[derive(Clone, Copy, Debug, PartialEq, ValueEnum)]
pub enum DndArg {
    On,
    Off,
    Toggle,
}

/// One line per entry, newest first (the daemon already orders them).
pub fn format_history(items: &[Notif]) -> String {
    items
        .iter()
        .map(|n| format!("{} {}: {}\n", n.id, n.app, n.summary))
        .collect()
}

pub async fn history(path: &Path) -> anyhow::Result<()> {
    let (mut lines, mut w) = connect(path).await?;
    w.write_all(b"{\"type\":\"history\"}\n").await?;
    let reply = timeout(Duration::from_secs(2), async {
        while let Some(l) = lines.next_line().await? {
            if l.contains(r#""type":"history""#) {
                return Ok(l);
            }
        }
        anyhow::bail!("daemon closed connection")
    })
    .await
    .map_err(|_| anyhow::anyhow!("daemon did not answer"))??;
    #[derive(serde::Deserialize)]
    struct Reply {
        items: Vec<Notif>,
        serving: bool,
    }
    let r: Reply = serde_json::from_str(&reply)?;
    if !r.serving {
        // Not an error: the history is simply not ours to show.
        eprintln!(
            "spectra: notification server is off (disabled, or another server owns the name)"
        );
        return Ok(());
    }
    print!("{}", format_history(&r.items));
    Ok(())
}

pub async fn clear(path: &Path) -> anyhow::Result<()> {
    send(path, serde_json::json!({"type":"clear"})).await
}

pub async fn delete(path: &Path, id: u32) -> anyhow::Result<()> {
    send(path, serde_json::json!({"type":"delete","id":id})).await
}

/// Do not disturb from a `state` line.
fn dnd_of(state: &str) -> anyhow::Result<bool> {
    let v: serde_json::Value = serde_json::from_str(state)?;
    v["notifications"]["dnd"]
        .as_bool()
        .ok_or_else(|| anyhow::anyhow!("the daemon does not report do not disturb"))
}

fn dnd_msg(set: DndChange) -> serde_json::Value {
    serde_json::json!({"type":"dnd","set":set})
}

fn on_off(on: bool) -> &'static str {
    if on { "on" } else { "off" }
}

/// Prints do not disturb (`on`/`off`); with `set`, changes it first and
/// prints the new state once the daemon reports it.
pub async fn dnd(path: &Path, set: Option<DndArg>) -> anyhow::Result<()> {
    let set = set.map(|s| match s {
        DndArg::On => DndChange::On,
        DndArg::Off => DndChange::Off,
        DndArg::Toggle => DndChange::Toggle,
    });
    let (mut lines, mut w) = connect(path).await?;
    let now = dnd_of(&next_state(&mut lines).await?)?;
    let Some(set) = set else {
        println!("{}", on_off(now));
        return Ok(());
    };
    let want = set.apply(now);
    if want != now {
        w.write_all(format!("{}\n", dnd_msg(set)).as_bytes())
            .await?;
        timeout(Duration::from_secs(2), async {
            loop {
                if dnd_of(&next_state(&mut lines).await?)? == want {
                    return anyhow::Ok(());
                }
            }
        })
        .await
        .map_err(|_| anyhow::anyhow!("daemon did not switch do not disturb"))??;
    }
    println!("{}", on_off(want));
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::Urgency;

    #[test]
    fn dnd_of_state_line() {
        let on = r#"{"type":"state","notifications":{"history":{"look":"stacks","place":"drawer"},"dnd":true}}"#;
        assert!(dnd_of(on).unwrap());
        let off = r#"{"type":"state","notifications":{"history":{"look":"stacks","place":"drawer"},"dnd":false}}"#;
        assert!(!dnd_of(off).unwrap());
        // An older daemon without the field.
        assert!(dnd_of(r#"{"type":"state"}"#).is_err());
    }

    #[test]
    fn dnd_msg_shape() {
        assert_eq!(
            dnd_msg(DndChange::Toggle),
            serde_json::json!({"type":"dnd","set":"toggle"})
        );
    }

    #[test]
    fn history_lines_are_id_app_summary() {
        let n = |id, app: &str, summary: &str| Notif {
            id,
            app: app.into(),
            summary: summary.into(),
            body: String::new(),
            icon: String::new(),
            image: None,
            urgency: Urgency::Normal,
            actions: vec![],
            time: 0,
            desktop_entry: None,
            origin: None,
            category: None,
            reply_placeholder: None,
        };
        assert_eq!(
            format_history(&[n(2, "B", "two"), n(1, "A", "one")]),
            "2 B: two\n1 A: one\n"
        );
    }
}

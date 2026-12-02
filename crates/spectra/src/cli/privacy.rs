//! `spectra privacy` (130): what a share hides now and why; `show`/`hide`
//! change it for this share only, `reset` goes back to config.

use std::fmt::Write;
use std::path::Path;

use clap::Subcommand;
use serde_json::{Value, json};

#[derive(Subcommand)]
pub enum PrivacyCmd {
    /// Show an item during this share (`all`: every item in [privacy.share] live).
    Show { item: String },
    /// Hide an item during this share (`all`: every live item).
    Hide { item: String },
    /// Back to [privacy.share] for this share.
    Reset,
}

pub async fn run(path: &Path, cmd: Option<PrivacyCmd>, json: bool) -> anyhow::Result<()> {
    let (op, items) = match cmd {
        None => ("status", vec![]),
        Some(PrivacyCmd::Show { item }) => ("show", vec![item]),
        Some(PrivacyCmd::Hide { item }) => ("hide", vec![item]),
        Some(PrivacyCmd::Reset) => ("reset", vec![]),
    };
    let msg = json!({"type": "privacy_override", "op": op, "items": items, "source": "cli"});
    let line = super::game::request(path, msg, "privacy").await?;
    let mut v: Value = serde_json::from_str(&line)?;
    if let Some(o) = v.as_object_mut() {
        o.remove("type");
    }
    if json {
        println!("{}", serde_json::to_string_pretty(&v)?);
    } else {
        print!("{}", render(&v["share_privacy"]));
    }
    match v["error"].as_str() {
        Some(e) if v["ok"] != true => anyhow::bail!("{e}"),
        _ => Ok(()),
    }
}

/// One line per item: hidden or shown, and why.
pub(super) fn render(p: &Value) -> String {
    let mut o = String::new();
    let state = match (p["active"] == true, p["held"] == true) {
        (true, _) => "sharing",
        (false, true) => "hold (the share is not confirmed yet; everything hidden)",
        _ => "no share (what config hides from the next one)",
    };
    let _ = writeln!(o, "{state}");
    for i in p["items"].as_array().into_iter().flatten() {
        let what = if i["hidden"] == true {
            "hidden"
        } else {
            "shown "
        };
        let why = match i["source"].as_str() {
            Some("override") => format!(
                "this share ({}, {})",
                i["by"].as_str().unwrap_or("?"),
                i["at"].as_str().unwrap_or("?")
            ),
            Some("window") => "a window share (window_shares = relaxed)".into(),
            _ => "config".into(),
        };
        let lock = if i["live"] == true { "" } else { "  (locked)" };
        let _ = writeln!(
            o,
            "  {:<14} {what}  {why}{lock}",
            i["name"].as_str().unwrap_or("")
        );
    }
    o
}

#[cfg(test)]
mod tests {
    #[test]
    fn renders_each_item_and_why() {
        let v = serde_json::json!({"active": true, "held": false, "items": [
            {"name": "music", "hidden": false, "source": "override", "by": "card", "at": "14:02:11", "live": true},
            {"name": "passwords", "hidden": true, "source": "config", "live": false},
        ]});
        let s = super::render(&v);
        assert_eq!(
            s,
            "sharing\n  music          shown   this share (card, 14:02:11)\n  passwords      hidden  config  (locked)\n"
        );
    }
}

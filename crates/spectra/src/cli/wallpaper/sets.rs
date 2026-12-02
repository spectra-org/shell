//! `spectra wallpaper sets …` and `set --set <name>` (128).

use std::path::Path;

use clap::Subcommand;
use spectra_core::model::{WallpaperList, WallpaperSet};

use super::super::{game::request, send};

#[derive(Subcommand)]
pub enum SetsCmd {
    /// List the sets: name, where each picture goes now, the colour source.
    List {
        #[arg(long)]
        json: bool,
    },
    /// Save what every monitor shows now as a set (replaces a saved one of
    /// that name).
    Save {
        name: String,
        /// Which picture drives the colours: left-of-main, main,
        /// right-of-main (any monitor spec) or all; unset: [theme] decides.
        #[arg(long)]
        seed: Option<String>,
    },
    /// Delete a saved set (declared ones live in the config).
    Delete { name: String },
    /// Apply the next set (by name).
    Next,
    /// Apply the previous set (by name).
    Previous,
    /// Apply a random other set.
    Random,
}

pub async fn run(path: &Path, cmd: Option<SetsCmd>) -> anyhow::Result<()> {
    let msg = |op: &str, name: Option<&str>, seed: Option<&str>| serde_json::json!({"type":"wallpaper_sets","op":op,"name":name,"seed":seed});
    match cmd.unwrap_or(SetsCmd::List { json: false }) {
        SetsCmd::List { json } => list(path, json).await,
        SetsCmd::Save { name, seed } => send(path, msg("save", Some(&name), seed.as_deref())).await,
        SetsCmd::Delete { name } => {
            let set = find(path, &name).await?;
            if set.config {
                anyhow::bail!("{name:?} is declared in the config; remove it there");
            }
            send(path, msg("delete", Some(&name), None)).await
        }
        SetsCmd::Next => send(path, msg("next", None, None)).await,
        SetsCmd::Previous => send(path, msg("previous", None, None)).await,
        SetsCmd::Random => send(path, msg("random", None, None)).await,
    }
}

/// `spectra wallpaper set --set <name>`.
pub async fn apply(path: &Path, name: &str) -> anyhow::Result<()> {
    find(path, name).await?;
    send(
        path,
        serde_json::json!({"type":"wallpaper_sets","op":"apply","name":name}),
    )
    .await
}

async fn fetch(path: &Path) -> anyhow::Result<WallpaperList> {
    let l = request(path, serde_json::json!({"type":"wallpapers"}), "wallpapers").await?;
    Ok(serde_json::from_str(&l)?)
}

async fn find(path: &Path, name: &str) -> anyhow::Result<WallpaperSet> {
    fetch(path)
        .await?
        .sets
        .into_iter()
        .find(|s| s.name == name)
        .ok_or_else(|| anyhow::anyhow!("no wallpaper set named {name:?}"))
}

async fn list(path: &Path, json: bool) -> anyhow::Result<()> {
    let l = fetch(path).await?;
    if json {
        println!("{}", serde_json::to_string_pretty(&l.sets)?);
    } else {
        print!("{}", format_sets(&l));
    }
    Ok(())
}

/// `* Mountains (config) colours: main` then one indented line per placed
/// monitor; `*` marks the set applied last (`~` when changed since).
pub fn format_sets(l: &WallpaperList) -> String {
    let mut out = String::new();
    for s in &l.sets {
        let mark = match &l.set {
            Some(a) if a.name == s.name && a.changed.is_empty() => "*",
            Some(a) if a.name == s.name => "~",
            _ => " ",
        };
        let src = if s.config { " (config)" } else { "" };
        let seed = s.seed.as_deref().unwrap_or("as [theme]");
        out.push_str(&format!("{mark} {}{src}  colours: {seed}\n", s.name));
        for (m, p) in &s.placed {
            out.push_str(&format!("    {m} {p}\n"));
        }
    }
    if out.is_empty() {
        out.push_str("no wallpaper sets\n");
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::ActiveSet;

    #[test]
    fn lines() {
        let l = WallpaperList {
            sets: vec![
                WallpaperSet {
                    name: "Fog".into(),
                    config: true,
                    seed: Some("all".into()),
                    placed: [("DP-1".to_string(), "/f.jpg".to_string())].into(),
                    ..WallpaperSet::default()
                },
                WallpaperSet {
                    name: "Mine".into(),
                    ..WallpaperSet::default()
                },
            ],
            set: Some(ActiveSet {
                name: "Mine".into(),
                changed: vec!["DP-1".into()],
            }),
            ..WallpaperList::default()
        };
        assert_eq!(
            format_sets(&l),
            "  Fog (config)  colours: all\n    DP-1 /f.jpg\n~ Mine  colours: as [theme]\n"
        );
        assert_eq!(
            format_sets(&WallpaperList::default()),
            "no wallpaper sets\n"
        );
    }
}

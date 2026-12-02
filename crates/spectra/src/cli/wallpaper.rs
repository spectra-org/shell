//! `spectra wallpaper [set|random|sets]`.

mod sets;

use std::path::{Path, PathBuf};

use clap::Subcommand;
use spectra_core::model::WallpaperMap;

use super::{connect, next_state, send};

#[derive(Subcommand)]
pub enum WallpaperCmd {
    /// Set the wallpaper (all monitors, or one with --monitor), or apply a
    /// set with --set <name>.
    Set {
        #[arg(required_unless_present = "set", conflicts_with = "set")]
        path: Option<PathBuf>,
        /// main, comms, media, a port name or desc:<text>.
        #[arg(long, conflicts_with = "set")]
        monitor: Option<String>,
        /// Apply the wallpaper set of this name.
        #[arg(long)]
        set: Option<String>,
    },
    /// Pick a random wallpaper.
    Random,
    /// Wallpaper sets: one picture per monitor (list when no command); by
    /// eye: the Sets tab of the launcher's wallpaper mode (Ctrl+Tab).
    Sets {
        #[command(subcommand)]
        cmd: Option<sets::SetsCmd>,
    },
}

pub async fn run(path: &Path, cmd: Option<WallpaperCmd>) -> anyhow::Result<()> {
    match cmd {
        None => show(path).await,
        Some(WallpaperCmd::Set {
            set: Some(name), ..
        }) => sets::apply(path, &name).await,
        Some(WallpaperCmd::Set {
            path: file,
            monitor,
            ..
        }) => match file {
            Some(file) => set(path, &file, monitor).await,
            None => anyhow::bail!("give a picture or --set <name>"),
        },
        Some(WallpaperCmd::Random) => {
            send(path, serde_json::json!({"type":"wallpaper_random"})).await
        }
        Some(WallpaperCmd::Sets { cmd }) => sets::run(path, cmd).await,
    }
}

/// One line per monitor, sorted by name: `DP-1 /a.jpg (cover)`; `-` for no path.
pub fn format_lines(map: &WallpaperMap) -> String {
    map.iter()
        .map(|(name, v)| {
            let fit = serde_json::to_value(v.fit)
                .ok()
                .and_then(|j| j.as_str().map(str::to_owned))
                .unwrap_or_default();
            format!("{name} {} ({fit})\n", v.path.as_deref().unwrap_or("-"))
        })
        .collect()
}

async fn show(path: &Path) -> anyhow::Result<()> {
    let (mut lines, _w) = connect(path).await?;
    let state = next_state(&mut lines).await?;
    #[derive(serde::Deserialize)]
    struct S {
        wallpaper: WallpaperMap,
    }
    let s: S = serde_json::from_str(&state)?;
    print!("{}", format_lines(&s.wallpaper));
    Ok(())
}

/// Absolute against the current directory; `spectra: no such file: <path>` if missing.
async fn set(path: &Path, file: &Path, monitor: Option<String>) -> anyhow::Result<()> {
    let abs = std::path::absolute(file)?;
    if !abs.is_file() {
        anyhow::bail!("no such file: {}", abs.display());
    }
    let abs = abs
        .to_str()
        .ok_or_else(|| anyhow::anyhow!("path is not valid UTF-8: {}", abs.display()))?;
    send(
        path,
        serde_json::json!({"type":"wallpaper","path":abs,"monitor":monitor}),
    )
    .await
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{Fit, WallpaperView};

    #[test]
    fn lines_sorted() {
        let mut m = WallpaperMap::new();
        m.insert(
            "DP-3".into(),
            WallpaperView {
                path: None,
                fit: Fit::Contain,
            },
        );
        m.insert(
            "DP-1".into(),
            WallpaperView {
                path: Some("/a.jpg".into()),
                fit: Fit::Cover,
            },
        );
        assert_eq!(format_lines(&m), "DP-1 /a.jpg (cover)\nDP-3 - (contain)\n");
    }
}

//! The theme module's loop: publishes the scheme and the look, follows the
//! wallpaper when that is the source, writes theme.json.

use std::path::{Path, PathBuf};

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{LookInfo, ThemeInfo};
use spectra_core::rt::JoinSet;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_theme_file::ThemeFile;

use crate::{LookConfig, Source, ThemeConfig, dynamic, resolve};

/// Where the theme module reads and writes.
#[derive(Clone, Debug, Default)]
pub struct Files {
    /// User schemes (`~/.config/spectra/schemes`).
    pub schemes: Option<PathBuf>,
    /// `<state>/spectra/theme.json`.
    pub theme: Option<PathBuf>,
    /// The wallpaper analyses, a cache file.
    pub seeds: Option<PathBuf>,
    /// Pictures the wallpaper source never follows: the sharing wallpaper.
    pub hold_paths: Vec<String>,
}

/// The resolved look as a file: what every Quickshell app with the
/// shared kit reads (the shell, the music app), so they follow Spectra's
/// theme live without the daemon; spectra-theming renders other apps' colours
/// from it (116). The shape is `spectra_theme_file::ThemeFile`.
pub fn theme_file_json(
    info: &ThemeInfo,
    look: &LookInfo,
    transition: bool,
    schemes: Option<&Path>,
) -> String {
    let name = |v: serde_json::Value| v.as_str().map(str::to_string);
    ThemeFile {
        version: spectra_theme_file::VERSION,
        scheme: info.scheme.clone(),
        mode: name(serde_json::json!(info.mode)).unwrap_or_else(|| "dark".into()),
        colours: info.colours.clone(),
        base16: crate::base16::for_scheme(info, schemes),
        transition,
        style: name(serde_json::json!(look.style)),
        font: name(serde_json::json!(look.font)),
        preview: info.preview,
    }
    .to_json()
}

/// The wallpaper scheme theme.json still holds from the last run, so a
/// restart keeps those colours instead of flashing the fallback scheme.
fn last_wallpaper_scheme(file: Option<&Path>) -> Option<ThemeInfo> {
    let text = std::fs::read_to_string(file?).ok()?;
    let mut info: ThemeInfo = serde_json::from_str(&text).ok()?;
    // A preview left behind by a crash is no pick.
    info.preview = false;
    (info.scheme == dynamic::SCHEME_NAME).then_some(info)
}

/// Publishes the scheme and the look once (a config reload starts it
/// again), follows the wallpaper with `source = "wallpaper"`, and writes
/// every change to `files.theme`. Subscribed when called, so the first
/// settings (`theme.mode`) are never missed.
pub fn run(
    bus: Bus,
    theme: ThemeConfig,
    look: LookConfig,
    files: Files,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    // The file follows every later change from any source (the wallpaper
    // follower too), not only this start.
    let rx = bus.subscribe();
    let follow = bus.subscribe();
    run_with(bus, rx, follow, theme, look, files)
}

async fn run_with(
    bus: Bus,
    mut rx: spectra_core::rt::sync::broadcast::Receiver<Event>,
    follow: spectra_core::rt::sync::broadcast::Receiver<Event>,
    theme: ThemeConfig,
    look: LookConfig,
    files: Files,
) -> anyhow::Result<()> {
    let (mut info, warning) = resolve(&theme.scheme, files.schemes.as_deref());
    if let Some(w) = warning {
        eprintln!("{w}");
    }
    let wallpaper = theme.source == Source::Wallpaper;
    if wallpaper && let Some(last) = last_wallpaper_scheme(files.theme.as_deref()) {
        info = last;
    }
    let mut look = LookInfo {
        style: look.style,
        font: look.font,
        density: look.density,
        compact_below: look.compact_size(),
    };
    // Dropped with this future (config reload): the follower stops too.
    let mut tasks = JoinSet::new();
    let mut mode_noted = false;
    if wallpaper {
        tasks.spawn(dynamic::follow_wallpaper(
            bus.clone(),
            follow,
            theme.clone(),
            files.seeds.clone(),
            files.hold_paths.clone(),
        ));
    }
    let file = files.theme.as_deref();
    let schemes = files.schemes.as_deref();
    write_file(file, &info, &look, theme.transition, schemes);
    bus.publish(Event::slice(info.clone()));
    bus.publish(Event::slice(look));
    loop {
        match rx.recv().await {
            Ok(e) if e.part::<ThemeInfo>().is_some_and(|t| *t != info) => {
                info = e.part::<ThemeInfo>().unwrap().clone()
            }
            Ok(e) if e.part::<LookInfo>().is_some_and(|l| *l != look) => look = *e.part().unwrap(),
            Ok(Event::Settings { feature, values })
                if feature == "theme"
                    && !wallpaper
                    && !mode_noted
                    && values.get("mode").is_some_and(|v| !v.is_null()) =>
            {
                eprintln!(
                    "theme: theme.mode is held, but with source = \"scheme\" the scheme file decides light or dark"
                );
                mode_noted = true;
                continue;
            }
            Err(RecvError::Closed) => return Ok(()),
            _ => continue,
        }
        write_file(file, &info, &look, theme.transition, schemes);
    }
}

fn write_file(
    file: Option<&Path>,
    info: &ThemeInfo,
    look: &LookInfo,
    transition: bool,
    schemes: Option<&Path>,
) {
    if let Some(f) = file
        && let Err(e) =
            spectra_core::fsutil::write_atomic(f, &theme_file_json(info, look, transition, schemes))
    {
        eprintln!("theme: writing {}: {e}", f.display());
    }
    dynamic::debug::log(|| "theme.json written".into());
}

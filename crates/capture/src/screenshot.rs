//! Screenshots: picks saved by the shell and whole-monitor grabs, then the
//! `after` steps (clipboard, file, editor or notification).

use std::future::Future;
use std::io;
use std::os::unix::fs::DirBuilderExt;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{CaptureInfo, CaptureMonitor};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::sync::broadcast::error::RecvError;

use crate::config::{After, ScreenshotConfig};
use crate::names;
use crate::tools::{BoxFuture, Tools, notify};

/// Asks Hyprland for the monitors right now.
pub type MonitorsFn =
    Arc<dyn Fn() -> BoxFuture<'static, anyhow::Result<Vec<CaptureMonitor>>> + Send + Sync>;

/// `$XDG_RUNTIME_DIR/spectra/shots`, if the runtime directory is known.
pub fn temp_dir() -> Option<PathBuf> {
    let r = std::env::var_os("XDG_RUNTIME_DIR").filter(|r| !r.is_empty())?;
    Some(PathBuf::from(r).join("spectra/shots"))
}

struct Ctx {
    bus: Bus,
    cfg: ScreenshotConfig,
    tools: Arc<dyn Tools>,
    temp_dir: PathBuf,
}

/// Empties `temp_dir` and creates it again with mode 0700.
fn prepare(temp_dir: &Path) -> io::Result<()> {
    match std::fs::remove_dir_all(temp_dir) {
        Err(e) if e.kind() != io::ErrorKind::NotFound => return Err(e),
        _ => {}
    }
    std::fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(temp_dir)
}

pub fn run_screenshot(
    bus: Bus,
    cfg: ScreenshotConfig,
    tools: Arc<dyn Tools>,
    temp_dir: PathBuf,
    monitors: MonitorsFn,
) -> impl Future<Output = anyhow::Result<()>> {
    run_with(bus, cfg, tools, temp_dir, monitors)
}

/// Subscribes at once (the daemon builds every module future before any
/// runs), then works in the returned future.
pub(crate) fn run_with(
    bus: Bus,
    cfg: ScreenshotConfig,
    tools: Arc<dyn Tools>,
    temp_dir: PathBuf,
    monitors: MonitorsFn,
) -> impl Future<Output = anyhow::Result<()>> {
    let rx = bus.subscribe();
    serve(rx, bus, cfg, tools, temp_dir, monitors)
}

async fn serve(
    mut rx: Receiver<Event>,
    bus: Bus,
    cfg: ScreenshotConfig,
    tools: Arc<dyn Tools>,
    temp_dir: PathBuf,
    monitors: MonitorsFn,
) -> anyhow::Result<()> {
    let prepared = if cfg.enable {
        match prepare(&temp_dir) {
            Ok(()) => true,
            Err(e) => {
                eprintln!(
                    "screenshot: disabled: cannot prepare {}: {e}",
                    temp_dir.display()
                );
                false
            }
        }
    } else {
        false
    };
    if !prepared {
        bus.publish(Event::slice(CaptureInfo::default()));
        loop {
            if let Err(RecvError::Closed) = rx.recv().await {
                return Ok(());
            }
        }
    };
    bus.publish(Event::slice(CaptureInfo {
        screenshot: true,
        temp_dir: Some(temp_dir.to_string_lossy().into_owned()),
    }));
    let ctx = Arc::new(Ctx {
        bus: bus.clone(),
        cfg,
        tools,
        temp_dir,
    });
    loop {
        match rx.recv().await {
            Ok(Event::Client(ClientMsg::ScreenshotTaken { file })) => {
                if !names::valid_temp_name(&file) {
                    eprintln!("screenshot: refusing file name {file:?}");
                    continue;
                }
                let path = ctx.temp_dir.join(&file);
                if !std::fs::symlink_metadata(&path).is_ok_and(|m| m.is_file()) {
                    eprintln!("screenshot: {file} is not in the temp directory");
                    continue;
                }
                spectra_core::rt::spawn(finish(ctx.clone(), path));
            }
            Ok(Event::Client(ClientMsg::ScreenshotMonitor)) => {
                spectra_core::rt::spawn(grab_monitor(ctx.clone(), monitors.clone(), None));
            }
            Ok(Event::Client(ClientMsg::ScreenshotOf { monitor })) => {
                let m = Some(monitor);
                spectra_core::rt::spawn(grab_monitor(ctx.clone(), monitors.clone(), m));
            }
            Ok(_) => {}
            Err(RecvError::Lagged(n)) => eprintln!("screenshot: bus lagged, skipped {n} events"),
            Err(RecvError::Closed) => return Ok(()),
        }
    }
}

fn file_label(p: &Path) -> String {
    p.file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_default()
}

/// `why` must be whole sentences; the log hint follows.
async fn note_failed(ctx: &Ctx, why: &str) {
    let args = vec![
        "Screenshot failed".to_string(),
        format!("{why} See the daemon log."),
    ];
    notify(ctx.tools.as_ref(), "screenshot", args).await;
}

/// Grabs `name` (e.g. the game's monitor), else the focused monitor, into
/// the temp directory, then runs the steps.
async fn grab_monitor(ctx: Arc<Ctx>, monitors: MonitorsFn, name: Option<String>) {
    match grab(&ctx, &monitors, name.as_deref()).await {
        Ok(path) => finish(ctx, path).await,
        Err(why) => note_failed(&ctx, &why).await,
    }
}

/// The grabbed file, or (already logged) a reason for the notification.
async fn grab(ctx: &Ctx, monitors: &MonitorsFn, name: Option<&str>) -> Result<PathBuf, String> {
    let all = monitors().await.map_err(|e| {
        eprintln!("screenshot: cannot list monitors: {e}");
        "Cannot list monitors."
    })?;
    let found = match name {
        Some(n) => all.iter().find(|m| m.name == n),
        None => all.iter().find(|m| m.focused),
    };
    let Some(m) = found else {
        eprintln!(
            "screenshot: no such monitor ({})",
            name.unwrap_or("focused")
        );
        return Err(match name {
            Some(_) => "No such monitor.".into(),
            None => "No focused monitor.".into(),
        });
    };
    let stamp = names::stamp(ctx.tools.as_ref()).await.map_err(|e| {
        eprintln!("screenshot: cannot read the time: {e}");
        "Cannot read the time."
    })?;
    // Claimed now, so a second press gets another name; grim fills it in.
    let (path, _) =
        names::reserve(&ctx.temp_dir, &format!("monitor-{stamp}"), "png").map_err(|e| {
            eprintln!("screenshot: cannot reserve a temp name: {e}");
            "Cannot create a temp file."
        })?;
    // grim's screen copy is not a share.
    ctx.bus.publish(Event::OwnCapture {
        monitors: vec![m.name.clone()],
        windows: Vec::new(),
    });
    let argv = ["grim", "-o", &m.name, &path.to_string_lossy()].map(String::from);
    if let Err(e) = ctx.tools.run(argv.to_vec()).await {
        let _ = std::fs::remove_file(&path);
        eprintln!("screenshot: grim failed for {}: {e}", m.name);
        return Err(format!("grim failed for {}.", m.name));
    }
    Ok(path)
}

/// Copies the temp file to `[screenshot] dir` under a fresh name.
async fn save(ctx: &Ctx, shot: &Path) -> anyhow::Result<PathBuf> {
    std::fs::create_dir_all(&ctx.cfg.dir)?;
    let stamp = names::stamp(ctx.tools.as_ref()).await?;
    let (dest, mut out) = names::reserve(&ctx.cfg.dir, &stamp, "png")?;
    if let Err(e) = std::fs::File::open(shot).and_then(|mut src| std::io::copy(&mut src, &mut out))
    {
        let _ = std::fs::remove_file(&dest);
        return Err(e.into());
    }
    Ok(dest)
}

/// swappy runs in the user's own environment, so it keeps their GTK theme.
/// Its default Save folder is `$XDG_DESKTOP_DIR`, set to `[screenshot] dir`
/// for swappy alone; a `save_dir` in the user's swappy config wins.
fn swappy_env(cfg: &ScreenshotConfig) -> Vec<(String, String)> {
    vec![(
        "XDG_DESKTOP_DIR".into(),
        cfg.dir.to_string_lossy().into_owned(),
    )]
}

async fn edit(ctx: &Ctx, shot: &Path) {
    let argv = vec!["swappy".into(), "-f".into(), shot.to_string_lossy().into()];
    if let Err(e) = ctx.tools.spawn_wait(argv, swappy_env(&ctx.cfg)).await {
        eprintln!("screenshot: editor for {} failed: {e}", file_label(shot));
    }
}

/// Clipboard, then file, then the editor or a notification. A failed step
/// logs and the others go on; if none worked the notification says so and
/// still offers Edit and Save. The temp file goes when all of it is over.
async fn finish(ctx: Arc<Ctx>, shot: PathBuf) {
    let after = &ctx.cfg.after;
    let label = file_label(&shot);
    let mut body = Vec::new();
    let mut failed = Vec::new();
    let mut saved = None;
    if after.contains(&After::Clipboard) {
        let argv = ["wl-copy", "--type", "image/png"].map(String::from);
        match ctx.tools.run_stdin(argv.to_vec(), shot.clone()).await {
            Ok(()) => body.push("Copied to clipboard".to_string()),
            Err(e) => {
                eprintln!("screenshot: clipboard copy of {label} failed: {e}");
                failed.push("Copying to the clipboard failed.");
            }
        }
    }
    if after.contains(&After::File) {
        match save(&ctx, &shot).await {
            Ok(p) => {
                body.push(format!("Saved to {}", p.display()));
                saved = Some(p);
            }
            Err(e) => {
                eprintln!("screenshot: saving {label} failed: {e}");
                failed.push("Saving failed.");
            }
        }
    }
    if after.contains(&After::Editor) {
        edit(&ctx, &shot).await;
    } else {
        // The temp file goes once this is over; a saved copy stays for
        // the history's picture.
        let picture = saved.as_deref().unwrap_or(&shot);
        let mut args = vec![
            "-h".to_string(),
            format!("string:image-path:{}", picture.display()),
            "--action=edit=Edit".into(),
        ];
        if saved.is_none() {
            args.push("--action=save=Save".into());
        }
        if body.is_empty() {
            let why = failed.join(" ");
            args.extend([
                "Screenshot failed".into(),
                format!("{why} See the daemon log."),
            ]);
        } else {
            args.extend(["Screenshot taken".into(), body.join("\n")]);
        }
        match notify(ctx.tools.as_ref(), "screenshot", args)
            .await
            .as_deref()
        {
            Some("edit") => edit(&ctx, &shot).await,
            Some("save") if saved.is_none() => match save(&ctx, &shot).await {
                Ok(p) => {
                    let args = vec![
                        "-h".into(),
                        format!("string:image-path:{}", p.display()),
                        "Screenshot saved".into(),
                        format!("Saved to {}", p.display()),
                    ];
                    notify(ctx.tools.as_ref(), "screenshot", args).await;
                }
                Err(e) => {
                    eprintln!("screenshot: saving {label} failed: {e}");
                    note_failed(&ctx, "Saving failed.").await;
                }
            },
            _ => {}
        }
    }
    if let Err(e) = std::fs::remove_file(&shot) {
        eprintln!("screenshot: removing {label} failed: {e}");
    }
}

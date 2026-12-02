//! The slow part of a start, run in a spawned task: region, monitors, file.

use std::io;
use std::path::PathBuf;

use spectra_core::model::CaptureMonitor;

use super::{Ctx, EXT, Picked, Press, TEMP_PREFIX};
use crate::names;
use crate::recorder::{RecordJob, Target};
use crate::tools::Tools;

/// Parses `WxH+X+Y`.
fn parse_geometry(s: &str) -> Option<(i32, i32, i32, i32)> {
    let mut parts = s.split('+');
    let (w, h) = parts.next()?.split_once('x')?;
    let (x, y) = (parts.next()?, parts.next()?);
    if parts.next().is_some() {
        return None;
    }
    Some((
        w.parse().ok()?,
        h.parse().ok()?,
        x.parse().ok()?,
        y.parse().ok()?,
    ))
}

fn fps(m: &CaptureMonitor) -> u32 {
    (m.refresh_hz.round() as u32).max(1)
}

/// The slow part of a start: region, monitors, time, file name.
pub(super) async fn prepare(ctx: &Ctx, press: Press) -> Picked {
    let region = if press.region {
        match pick_region(ctx.tools.as_ref()).await {
            Ok(Some(g)) => Some(g),
            Ok(None) => return Picked::Cancelled,
            Err(p) => return p,
        }
    } else {
        None
    };
    let monitors = match (ctx.monitors)().await {
        Ok(m) => m,
        Err(e) => {
            eprintln!("record: cannot list monitors: {e}");
            return Picked::Failed("Cannot list monitors.".into());
        }
    };
    let target = match region {
        Some(g) => match region_target(g, &monitors) {
            Some(t) => t,
            None => {
                eprintln!("record: Hyprland lists no monitors");
                return Picked::Failed("No monitors.".into());
            }
        },
        None => match monitors.iter().find(|m| m.focused) {
            Some(m) => Target::Monitor {
                name: m.name.clone(),
                fps: fps(m),
            },
            None => {
                eprintln!("record: no focused monitor");
                return Picked::Failed("No focused monitor.".into());
            }
        },
    };
    match claim_temp(ctx).await {
        Ok(output) => Picked::Job(
            RecordJob {
                target,
                sound: press.sound,
                extra_args: ctx.cfg.extra_args.clone(),
                output,
            },
            press.clipboard,
        ),
        Err(e) => {
            eprintln!(
                "record: cannot create a file in {}: {e}",
                ctx.cfg.dir.display()
            );
            Picked::Failed("Cannot create the file.".into())
        }
    }
}

/// Ok(None) means cancelled: slurp exited non-zero, or the selection is empty.
async fn pick_region(tools: &dyn Tools) -> Result<Option<String>, Picked> {
    let argv = ["slurp", "-f", "%wx%h+%x+%y"].map(String::from).to_vec();
    let out = match tools.run(argv).await {
        Ok(o) => o,
        Err(e) if e.kind() == io::ErrorKind::Other => {
            eprintln!("record: region pick cancelled: {e}");
            return Ok(None);
        }
        Err(e) => {
            eprintln!("record: cannot run slurp: {e}");
            return Err(Picked::Failed("Cannot run slurp.".into()));
        }
    };
    let geometry = out.trim();
    match parse_geometry(geometry) {
        Some((w, h, ..)) if w >= 1 && h >= 1 => Ok(Some(geometry.to_string())),
        Some(_) => Ok(None),
        None => {
            eprintln!("record: slurp printed {geometry:?}");
            Err(Picked::Failed("Cannot read the region.".into()))
        }
    }
}

/// The fastest monitor the region touches, else the fastest of all.
fn region_target(geometry: String, monitors: &[CaptureMonitor]) -> Option<Target> {
    let (w, h, x, y) = parse_geometry(&geometry)?;
    let touched = monitors.iter().filter(|m| m.touches(x, y, w, h)).map(fps);
    let fps = touched.max().or_else(|| monitors.iter().map(fps).max())?;
    Some(Target::Region { geometry, fps })
}

async fn claim_temp(ctx: &Ctx) -> anyhow::Result<PathBuf> {
    let stamp = names::stamp(ctx.tools.as_ref()).await?;
    std::fs::create_dir_all(&ctx.cfg.dir)?;
    let stem = format!("{TEMP_PREFIX}{stamp}");
    Ok(names::reserve(&ctx.cfg.dir, &stem, EXT)?.0)
}

//! `spectra-share-picker`: xdg-desktop-portal-hyprland's
//! `screencopy:custom_picker_binary`. xdph runs it with the outputs, windows
//! and workspaces it can share in the environment and reads one
//! `[SELECTION]` line from its stdout (nothing = cancelled), waiting with no
//! limit of its own. So it always ends: the picker's Quickshell process
//! (`share-picker.qml`) gets [`config::Config::timeout`], a picker that never
//! comes up hands over to xdph's own hyprland-share-picker (or cancels), and
//! the picker dies with this process.
//!
//! Window titles go from xdph's environment to the picker's process and its
//! screen only; this side reads ids (009).

pub mod config;
pub mod fallback;
pub mod focus;
pub mod launch;
pub mod session;
pub mod xdph;

use std::io::Write;
use std::time::Duration;

use crate::xdph::Lists;

use config::{Config, Fallback};
use session::{Outcome, Timing};

/// What the picker's QML gets in `SPECTRA_SHARE_PICKER`.
/// `screen`: where it opens (the focused monitor, else the main one).
pub fn settings_json(cfg: &Config, xdph_allows: bool, screen: Option<&str>) -> String {
    serde_json::json!({
        "screen": screen.unwrap_or(""),
        "restore": cfg.restore_start(xdph_allows),
        "refresh": cfg.refresh,
        "section": cfg.section,
        "timeout": cfg.timeout,
    })
    .to_string()
}

/// The whole run; the exit code for xdph (0 with a selection printed).
pub fn main(args: Vec<String>) -> i32 {
    // xdph gone: so are we, and with us the picker (its own death signal).
    let _ = rustix::process::set_parent_process_death_signal(Some(rustix::process::Signal::TERM));
    let (cfg, main) = config::load();
    let screen = focus::focused().or(main);
    let xdph_allows = args.iter().any(|a| a == "--allow-token");
    let lists = Lists::from_env();
    let log = launch::log_path();
    if let Some(d) = log.as_deref().and_then(std::path::Path::parent) {
        let _ = std::fs::create_dir_all(d);
    }
    let note = |msg: &str| {
        if let Some(p) = &log
            && let Ok(mut f) = std::fs::OpenOptions::new()
                .create(true)
                .append(true)
                .open(p)
        {
            let _ = writeln!(f, "share-picker: {msg}");
        }
    };
    note(&format!(
        "{} outputs, {} windows, {} workspaces",
        lists.outputs.len(),
        lists.windows.len(),
        lists.workspaces.len()
    ));
    note(&format!(
        "opens on {}",
        screen.as_deref().unwrap_or("the first screen")
    ));

    let outcome = match launch::Private::new() {
        Ok(dir) => {
            let shell = launch::SPEC.default_dir();
            let entry = launch::SPEC.entry(&shell);
            let qs = launch::Qs {
                qs: spectra_qsapp::qs::qs_for(None, &entry),
                entry,
                log: log.clone(),
                settings: settings_json(&cfg, xdph_allows, screen.as_deref()),
            };
            let t = Timing::new(Duration::from_secs(cfg.timeout));
            session::run(&qs, &dir.0.join("s"), &lists, &t)
        }
        Err(_) => Outcome::Fallback("no runtime dir"),
    };

    match outcome {
        Outcome::Selected(s) => {
            // The target only: never a title (the line has none).
            note(&format!("picked: {}", s.line().trim()));
            let mut out = std::io::stdout().lock();
            if out
                .write_all(s.line().as_bytes())
                .and_then(|_| out.flush())
                .is_err()
            {
                return 1;
            }
            0
        }
        Outcome::Cancel(why) => {
            note(&format!("cancelled ({why})"));
            1
        }
        Outcome::Fallback(why) => match cfg.fallback {
            Fallback::Hyprland => {
                note(&format!(
                    "Spectra's picker didn't come up ({why}); hyprland-share-picker"
                ));
                let limit = Duration::from_secs(cfg.timeout);
                match fallback::run(&fallback::binary(), &args, limit) {
                    Ok(Some(out)) => {
                        let mut o = std::io::stdout().lock();
                        let _ = o.write_all(&out).and_then(|_| o.flush());
                        i32::from(!String::from_utf8_lossy(&out).contains("[SELECTION]"))
                    }
                    Ok(None) => {
                        note("hyprland-share-picker: timed out");
                        1
                    }
                    Err(e) => {
                        note(&format!("hyprland-share-picker: {e}"));
                        1
                    }
                }
            }
            Fallback::Cancel => {
                note(&format!(
                    "Spectra's picker didn't come up ({why}); cancelled"
                ));
                1
            }
        },
    }
}

//! The recording's files: the temp file's final name and the state file a
//! later daemon resumes from.

use std::io;
use std::os::unix::ffi::OsStrExt;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use percent_encoding::{AsciiSet, NON_ALPHANUMERIC, percent_encode};
use serde::{Deserialize, Serialize};

use super::notes::note_failed;
use super::{Active, Ctx, EXT, Stage, State, TEMP_PREFIX};
use crate::names;
use crate::tools::notify;

/// What a later daemon needs to take over or recover a recording.
#[derive(Serialize, Deserialize)]
struct Saved {
    pid: u32,
    temp: PathBuf,
    clipboard: bool,
}

/// `file:///...`, percent-encoded.
pub(crate) fn file_uri(path: &Path) -> String {
    const KEEP: &AsciiSet = &NON_ALPHANUMERIC
        .remove(b'/')
        .remove(b'-')
        .remove(b'_')
        .remove(b'.')
        .remove(b'~');
    format!(
        "file://{}",
        percent_encode(path.as_os_str().as_bytes(), KEEP)
    )
}

/// `recording_<YYYYMMDD>_<HH-MM-SS>` from a temp file's name (its stamp is the
/// start of the recording). None if it isn't one of our temp files.
fn final_stem(temp: &Path) -> Option<String> {
    let name = temp.file_name()?.to_str()?;
    let rest = name
        .strip_prefix(TEMP_PREFIX)?
        .strip_suffix(EXT)?
        .strip_suffix('.')?;
    let (stamp, tail) = rest.split_at_checked(14)?;
    let tail_ok = tail.is_empty()
        || tail
            .strip_prefix('-')
            .is_some_and(|n| !n.is_empty() && n.bytes().all(|b| b.is_ascii_digit()));
    if !tail_ok || !stamp.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    let (d, t) = stamp.split_at(8);
    Some(format!(
        "recording_{d}_{}-{}-{}",
        &t[..2],
        &t[2..4],
        &t[4..6]
    ))
}

pub(super) fn has_content(p: &Path) -> bool {
    std::fs::symlink_metadata(p).is_ok_and(|m| m.is_file() && m.len() > 0)
}

/// Moves a temp file to its final name beside it. Never overwrites.
pub(super) fn move_to_final(temp: &Path) -> io::Result<PathBuf> {
    let stem = final_stem(temp)
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "not a recording temp file"))?;
    let dir = temp.parent().unwrap_or(Path::new("."));
    let (dest, _claim) = names::reserve(dir, &stem, EXT)?;
    if let Err(e) = std::fs::rename(temp, &dest) {
        let _ = std::fs::remove_file(&dest);
        return Err(e);
    }
    Ok(dest)
}

/// Written beside the final place and renamed, so it is whole or absent. A
/// failure costs only the takeover by a later daemon.
pub(super) fn save_state(ctx: &Ctx, pid: u32, temp: &Path, clipboard: bool) {
    let saved = Saved {
        pid,
        temp: temp.to_path_buf(),
        clipboard,
    };
    let result = serde_json::to_vec(&saved)
        .map_err(io::Error::from)
        .and_then(|json| {
            if let Some(dir) = ctx.state_file.parent() {
                std::fs::create_dir_all(dir)?;
            }
            let part = ctx.state_file.with_extension("json.part");
            std::fs::write(&part, json)?;
            std::fs::rename(&part, &ctx.state_file)
        });
    if let Err(e) = result {
        eprintln!(
            "record: cannot write {}: {e}; a later daemon won't find this recording",
            ctx.state_file.display()
        );
    }
}

pub(super) fn remove_state(ctx: &Ctx) {
    match std::fs::remove_file(&ctx.state_file) {
        Err(e) if e.kind() != io::ErrorKind::NotFound => {
            eprintln!("record: cannot remove {}: {e}", ctx.state_file.display());
        }
        _ => {}
    }
}

/// At daemon start: take over a live recorder, or rescue its file.
pub(super) fn resume(ctx: &Arc<Ctx>) -> State {
    let text = match std::fs::read_to_string(&ctx.state_file) {
        Ok(t) => t,
        Err(e) if e.kind() == io::ErrorKind::NotFound => return State::Idle,
        Err(e) => {
            eprintln!("record: ignoring {}: {e}", ctx.state_file.display());
            remove_state(ctx);
            return State::Idle;
        }
    };
    let saved = serde_json::from_str::<Saved>(&text)
        .ok()
        .filter(|s| final_stem(&s.temp).is_some());
    let Some(saved) = saved else {
        eprintln!("record: ignoring corrupt {}", ctx.state_file.display());
        remove_state(ctx);
        return State::Idle;
    };
    if let Some(rec) = ctx.recorder.adopt(saved.pid) {
        eprintln!("record: took over the running recording, pid {}", saved.pid);
        return State::Active(Active {
            rec,
            temp: saved.temp,
            clipboard: saved.clipboard,
            start_note: None,
            stage: Stage::Recording,
        });
    }
    recover(ctx, &saved.temp);
    remove_state(ctx);
    State::Idle
}

fn recover(ctx: &Arc<Ctx>, temp: &Path) {
    if !has_content(temp) {
        eprintln!("record: recorder is gone and left no recording");
        let _ = std::fs::remove_file(temp);
        return;
    }
    match move_to_final(temp) {
        Ok(path) => {
            let body = format!("Saved in {}. It may be cut off at the end.", path.display());
            let c = ctx.clone();
            spectra_core::rt::spawn(async move {
                let args = vec!["Recording recovered".to_string(), body];
                notify(c.tools.as_ref(), "record", args).await;
            });
        }
        Err(e) => {
            let temp = temp.display();
            eprintln!("record: cannot recover {temp}: {e}");
            let body = format!("Cannot rename the file; it stays at {temp}. See the daemon log.");
            note_failed(ctx, None, body);
        }
    }
}

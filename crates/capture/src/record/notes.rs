//! Notifications about a recording and the clipboard copy, each in a
//! spawned task that outlives the state.

use std::io::Write;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use spectra_core::rt::JoinHandle;

use super::{COPY_WAIT, Ctx, ID_WAIT, file_uri};
use crate::names;
use crate::tools::notify;

/// `-r <id>` if the start notification gave one in time.
async fn replacing(start_note: Option<JoinHandle<Option<String>>>) -> Vec<String> {
    let Some(start_note) = start_note else {
        return Vec::new();
    };
    match spectra_core::rt::time::timeout(ID_WAIT, start_note).await {
        Ok(Ok(Some(id))) => vec!["-r".into(), id],
        _ => Vec::new(),
    }
}

pub(super) fn note_failed(
    ctx: &Arc<Ctx>,
    start_note: Option<JoinHandle<Option<String>>>,
    body: String,
) {
    let c = ctx.clone();
    spectra_core::rt::spawn(async move {
        let mut args = replacing(start_note).await;
        args.extend(["Recording failed".to_string(), body]);
        notify(c.tools.as_ref(), "record", args).await;
    });
}

/// The stop notification and whichever of its buttons gets pressed.
pub(super) async fn note_stopped(
    ctx: Arc<Ctx>,
    path: PathBuf,
    start_note: Option<JoinHandle<Option<String>>>,
) {
    let mut args = replacing(start_note).await;
    args.extend([
        "--action=watch=Watch".to_string(),
        "--action=open=Open".to_string(),
        "--action=delete=Delete".to_string(),
        "Recording stopped".to_string(),
        format!("Saved in {}", path.display()),
    ]);
    let open = match notify(ctx.tools.as_ref(), "record", args).await.as_deref() {
        Some("watch") => path.clone(),
        Some("open") => path.parent().unwrap_or(Path::new(".")).to_path_buf(),
        Some("delete") => {
            if let Err(e) = std::fs::remove_file(&path) {
                eprintln!("record: cannot delete {}: {e}", path.display());
            }
            return;
        }
        _ => return,
    };
    // No pipes: what xdg-open starts can outlive it.
    let argv = vec!["xdg-open".to_string(), open.to_string_lossy().into_owned()];
    if let Err(e) = ctx.tools.spawn_wait(argv, Vec::new()).await {
        eprintln!("record: cannot open {}: {e}", open.display());
    }
}

/// Copies the file's URI. Through a small file and `run_stdin`, as wl-copy
/// stays in the background and would hold a pipe open.
pub(super) async fn copy_uri(ctx: Arc<Ctx>, path: PathBuf) {
    let dir = ctx.state_file.parent().unwrap_or(Path::new("."));
    let uri_file = std::fs::create_dir_all(dir)
        .and_then(|()| names::reserve(dir, ".recording-uri", "txt"))
        .and_then(|(p, mut f)| {
            write!(f, "{}\r\n", file_uri(&path))?;
            Ok(p)
        });
    let uri_file = match uri_file {
        Ok(p) => p,
        Err(e) => return eprintln!("record: cannot prepare the clipboard copy: {e}"),
    };
    let argv = ["wl-copy", "--type", "text/uri-list"].map(String::from);
    let copy = ctx.tools.run_stdin(argv.to_vec(), uri_file.clone());
    match spectra_core::rt::time::timeout(COPY_WAIT, copy).await {
        Ok(Ok(())) => {}
        Ok(Err(e)) => eprintln!("record: clipboard copy failed: {e}"),
        Err(_) => eprintln!("record: clipboard copy timed out"),
    }
    let _ = std::fs::remove_file(&uri_file);
}

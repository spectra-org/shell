//! File names: local-time stamps from `date`, no overwriting, safe temp names.

use std::io;
use std::path::{Path, PathBuf};

use crate::tools::Tools;

/// `YYYYMMDDHHMMSS` in local time.
pub async fn stamp(tools: &dyn Tools) -> io::Result<String> {
    let out = tools
        .run(vec!["date".into(), "+%Y%m%d%H%M%S".into()])
        .await?;
    let s = out.trim();
    if s.len() == 14 && s.bytes().all(|b| b.is_ascii_digit()) {
        Ok(s.to_string())
    } else {
        Err(io::Error::other(format!("date printed {s:?}")))
    }
}

/// A plain `*.png` file name, nothing that could leave the temp directory.
pub fn valid_temp_name(name: &str) -> bool {
    let Some(stem) = name.strip_suffix(".png") else {
        return false;
    };
    !stem.is_empty()
        && !stem.starts_with('.')
        && stem
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'-' | b'_' | b'.'))
}

/// Claims a name: creates the file with `create_new`, so
/// two callers can never get the same one. Take the first free `stem.ext`,
/// `stem-1.ext`, ...
pub fn reserve(dir: &Path, stem: &str, ext: &str) -> io::Result<(PathBuf, std::fs::File)> {
    for n in 0.. {
        let name = if n == 0 {
            format!("{stem}.{ext}")
        } else {
            format!("{stem}-{n}.{ext}")
        };
        let path = dir.join(name);
        match std::fs::OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(&path)
        {
            Ok(f) => return Ok((path, f)),
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => {}
            Err(e) => return Err(e),
        }
    }
    unreachable!("unbounded range")
}

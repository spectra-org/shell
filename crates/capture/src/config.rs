//! `[screenshot]` and `[record]`.

use std::path::{Path, PathBuf};

use anyhow::{anyhow, bail};
use serde::{Deserialize, Deserializer};

/// The recorders `[record] recorder` accepts.
pub const RECORDERS: &[&str] = &["gpu-screen-recorder"];

/// One step after a screenshot is taken.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum After {
    /// Copy it to the clipboard.
    Clipboard,
    /// Open it in swappy.
    Editor,
    /// Save it to `dir`.
    File,
}

/// `after = "clipboard"` or `after = ["clipboard", "file"]`.
fn after_list<'de, D: Deserializer<'de>>(d: D) -> Result<Vec<After>, D::Error> {
    #[derive(Deserialize)]
    #[serde(untagged)]
    enum OneOrMany {
        One(After),
        Many(Vec<After>),
    }
    Ok(match OneOrMany::deserialize(d)? {
        OneOrMany::One(a) => vec![a],
        OneOrMany::Many(v) => v,
    })
}

/// Expands a leading `~/` (or a lone `~`) with `home`. Anything else is kept.
pub fn expand_tilde(s: &str, home: Option<&Path>) -> PathBuf {
    match (home, s.strip_prefix("~/")) {
        (Some(h), Some(rest)) => h.join(rest),
        (Some(h), None) if s == "~" => h.to_path_buf(),
        _ => PathBuf::from(s),
    }
}

fn home() -> Option<PathBuf> {
    std::env::var_os("HOME")
        .filter(|h| !h.is_empty())
        .map(PathBuf::from)
}

fn dir_from<'de, D: Deserializer<'de>>(d: D) -> Result<PathBuf, D::Error> {
    Ok(expand_tilde(&String::deserialize(d)?, home().as_deref()))
}

fn default_dir(rest: &str) -> PathBuf {
    expand_tilde(&format!("~/{rest}"), home().as_deref())
}

fn check_dir(dir: &Path) -> anyhow::Result<()> {
    if dir.as_os_str().is_empty() {
        bail!("dir must not be empty");
    }
    if dir.starts_with("~") {
        bail!("dir {dir:?} needs HOME, which is unset");
    }
    Ok(())
}

/// `[screenshot]`: the area picker and monitor shots.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct ScreenshotConfig {
    /// Off: screenshots do nothing.
    pub enable: bool,
    /// What happens after a shot, in order (one value or a list); without
    /// `editor`, a notification offers Edit and Save.
    #[serde(deserialize_with = "after_list")]
    pub after: Vec<After>,
    /// Where shots are saved (`file`, the notification's Save, swappy's
    /// default folder); `~/` is expanded.
    #[serde(deserialize_with = "dir_from")]
    pub dir: PathBuf,
}

impl Default for ScreenshotConfig {
    fn default() -> Self {
        Self {
            enable: true,
            after: vec![After::Clipboard],
            dir: default_dir("Pictures/Screenshots"),
        }
    }
}

impl ScreenshotConfig {
    pub fn validate(&self) -> anyhow::Result<()> {
        self.validate_inner()
            .map_err(|e| anyhow!("screenshot: {e}"))
    }

    fn validate_inner(&self) -> anyhow::Result<()> {
        if self.after.is_empty() {
            bail!("after must name at least one of clipboard, editor, file");
        }
        for (i, a) in self.after.iter().enumerate() {
            if self.after[..i].contains(a) {
                bail!("after: {a:?} is listed twice");
            }
        }
        check_dir(&self.dir)
    }
}

/// `[record]`: screen recording.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct RecordConfig {
    /// Off: `spectra record` does nothing.
    pub enable: bool,
    /// The recorder adapter; only `"gpu-screen-recorder"` so far.
    pub recorder: String,
    /// Where recordings are saved; `~/` is expanded.
    #[serde(deserialize_with = "dir_from")]
    pub dir: PathBuf,
    /// More arguments for the recorder (after `-v no`, so not `-v`).
    pub extra_args: Vec<String>,
}

impl Default for RecordConfig {
    fn default() -> Self {
        Self {
            enable: true,
            recorder: RECORDERS[0].into(),
            dir: default_dir("Videos/Recordings"),
            extra_args: Vec::new(),
        }
    }
}

impl RecordConfig {
    pub fn validate(&self) -> anyhow::Result<()> {
        self.validate_inner().map_err(|e| anyhow!("record: {e}"))
    }

    fn validate_inner(&self) -> anyhow::Result<()> {
        if !RECORDERS.contains(&self.recorder.as_str()) {
            bail!(
                "recorder {:?} is unknown; choices: {}",
                self.recorder,
                RECORDERS.join(", ")
            );
        }
        check_dir(&self.dir)
    }
}

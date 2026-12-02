//! xdg-desktop-portal-hyprland's share-picker contract (123; xdph 1.5.0,
//! `src/shared/ScreencopyShared.cpp`): the lists it hands its picker in the
//! environment, and the `[SELECTION]` line it reads back.
//!
//! Only ids leave this module: output names and boxes, window handles and
//! addresses, workspace ids and names. Window classes and titles are stepped
//! over, never kept (009); the picker's own process shows them.

mod lists;

pub use lists::{Lists, Output, Window, Workspace, parse_outputs, parse_windows, parse_workspaces};

use serde::Deserialize;

/// What the picker chose, as it reports it (one JSON line).
#[derive(Debug, Clone, PartialEq, Eq, Deserialize)]
#[serde(tag = "kind", rename_all = "lowercase", deny_unknown_fields)]
pub enum Choice {
    Screen {
        output: String,
        #[serde(default)]
        restore: bool,
    },
    Window {
        handle: u32,
        #[serde(default)]
        restore: bool,
    },
    Workspace {
        id: u64,
        #[serde(default)]
        restore: bool,
    },
    Region {
        output: String,
        x: u32,
        y: u32,
        w: u32,
        h: u32,
        #[serde(default)]
        restore: bool,
    },
}

/// A choice checked against what xdph offered.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Selection {
    target: String,
    restore: bool,
}

impl Selection {
    /// The line xdph looks for: `[SELECTION]<flags>/<target>`, `r` = the
    /// app may get a restore token.
    pub fn line(&self) -> String {
        let flags = if self.restore { "r" } else { "" };
        format!("[SELECTION]{flags}/{}\n", self.target)
    }
}

impl Choice {
    /// Parses the picker's answer line; `None` for anything malformed.
    pub fn parse(line: &str) -> Option<Choice> {
        serde_json::from_str(line.trim()).ok()
    }

    /// The selection, only for something xdph offered (a region also has to
    /// lie inside its output); `None` = cancel.
    pub fn check(&self, lists: &Lists) -> Option<Selection> {
        let (target, restore) = match self {
            Choice::Screen { output, restore } => {
                lists.output(output)?;
                (format!("screen:{output}"), *restore)
            }
            Choice::Window { handle, restore } => {
                lists.windows.iter().find(|w| w.handle == *handle)?;
                (format!("window:{handle}"), *restore)
            }
            Choice::Workspace { id, restore } => {
                lists.workspaces.iter().find(|w| w.id == *id && *id != 0)?;
                (format!("workspace-id:{id}"), *restore)
            }
            Choice::Region {
                output,
                x,
                y,
                w,
                h,
                restore,
            } => {
                let o = lists.output(output)?;
                let fits = |pos: u32, len: u32, max: i32| {
                    len > 0 && i64::from(pos) + i64::from(len) <= i64::from(max)
                };
                if !fits(*x, *w, o.w) || !fits(*y, *h, o.h) {
                    return None;
                }
                (format!("region:{output}@{x},{y},{w},{h}"), *restore)
            }
        };
        Some(Selection { target, restore })
    }
}

#[cfg(test)]
mod tests;

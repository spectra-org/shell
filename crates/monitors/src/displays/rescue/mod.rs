//! Windows come back (182): when a monitor goes away its windows stay
//! reachable, and when it returns they go back. How depends on how the
//! compositor numbers workspaces (`WorkspaceScheme`, asked through the
//! backend port) and `[displays] rescue`: one row of workspaces moves whole
//! workspaces (`workspaces`); a range per monitor (hyprsplit), where Super+N
//! reaches only the focused monitor's own range, moves each window into the
//! same slot of the remaining monitor's range (`windows`). Pure: the
//! service feeds snapshots and carries out the moves.

mod windows;
mod workspaces;

pub use windows::{Away, WindowRescue};
pub use workspaces::WorkspaceRescue;

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};
use spectra_core::displays::WorkspaceScheme;
use spectra_core::model::{Snapshot, WindowMove, WorkspaceMove};

/// Hyprland's stand-ins when no real monitor is left.
pub fn stand_in(name: &str) -> bool {
    name.starts_with("FALLBACK") || name.starts_with("HEADLESS")
}

/// `[displays] rescue`: how windows come back.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, PartialEq, Eq, Default, schemars::JsonSchema,
)]
#[schemars(rename = "RescueMode")]
#[serde(rename_all = "lowercase")]
pub enum Mode {
    /// `windows` when the compositor numbers workspaces per monitor
    /// (hyprsplit, split-monitor-workspaces), else `workspaces`.
    #[default]
    Auto,
    /// Whole workspaces go to the main monitor and back.
    Workspaces,
    /// Each window goes into the same slot of the main monitor's workspaces
    /// and back (needs a per-monitor scheme; else as `workspaces`).
    Windows,
    /// Nothing moves.
    Off,
}

impl Mode {
    /// Whether the scheme decides (the service asks the backend only then).
    pub fn needs_scheme(self) -> bool {
        matches!(self, Mode::Auto | Mode::Windows)
    }
}

/// What a strategy sees of one snapshot.
pub struct Now<'a> {
    pub snap: &'a Snapshot,
    /// The main monitor's connector.
    pub main: Option<&'a str>,
    pub scheme: &'a WorkspaceScheme,
    /// Plan nothing this time (the dock layouts restore this set).
    pub hold: bool,
}

/// What one snapshot asks for.
#[derive(Debug, Default, PartialEq)]
pub struct Step {
    pub moves: Vec<WorkspaceMove>,
    pub windows: Vec<WindowMove>,
    /// What is remembered changed (persist it).
    pub dirty: bool,
}

/// A way to bring windows back.
pub trait Strategy {
    fn observe(&mut self, now: &Now<'_>) -> Step;
}

#[derive(Debug, Default)]
pub struct Rescue {
    pub workspaces: WorkspaceRescue,
    pub windows: WindowRescue,
}

impl Rescue {
    pub fn new(homes: BTreeMap<i64, String>, away: BTreeMap<String, Away>) -> Rescue {
        Rescue {
            workspaces: WorkspaceRescue::new(homes),
            windows: WindowRescue::new(away),
        }
    }

    /// The strategy for this mode and scheme.
    pub fn strategy(&mut self, mode: Mode, scheme: &WorkspaceScheme) -> Option<&mut dyn Strategy> {
        match (mode, scheme) {
            (Mode::Off, _) => None,
            (Mode::Workspaces, _) | (_, WorkspaceScheme::Global) => Some(&mut self.workspaces),
            (Mode::Auto | Mode::Windows, WorkspaceScheme::PerOutput(_)) => Some(&mut self.windows),
        }
    }

    pub fn observe(&mut self, mode: Mode, now: &Now<'_>) -> Step {
        match self.strategy(mode, now.scheme) {
            Some(s) => s.observe(now),
            None => Step::default(),
        }
    }
}

#[cfg(test)]
#[path = "mod_tests.rs"]
mod tests;

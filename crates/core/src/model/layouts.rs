use serde::{Deserialize, Serialize};

/// A workspace to put on a monitor (a connector name, as Hyprland knows
/// it now): crates/hyprland moves it.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct WorkspaceMove {
    pub workspace: i64,
    pub monitor: String,
}

/// A window to put on a workspace (its address, as Hyprland knows it now),
/// and that workspace on a monitor.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct WindowMove {
    pub address: String,
    pub workspace: i64,
    pub monitor: String,
}

/// One remembered layout, as `spectra monitors layouts` lists it.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct LayoutSummary {
    pub name: String,
    /// The set of monitors it belongs to (stable specs, ` + ` between).
    pub key: String,
    pub workspaces: usize,
    /// The monitors connected now are this set.
    pub current: bool,
}

/// Dock and undock layouts (166 DK2): what is remembered, and the last
/// restore (the shell shows a pill when `restored_seq` grows).
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct LayoutsInfo {
    pub enable: bool,
    pub saved: Vec<LayoutSummary>,
    /// The layout restored last, `None` before the first restore.
    pub restored: Option<String>,
    pub restored_seq: u64,
}

crate::part!(LayoutsInfo = "layouts");

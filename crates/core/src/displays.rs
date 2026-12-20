//! The display backend port (182): what the display domain
//! (crates/monitors) needs from a compositor. The Hyprland adapter lives in
//! crates/hyprland; a fake in the domain's tests.

use std::collections::BTreeMap;

use crate::model::{Output, OutputSetting, WindowMove, WorkspaceMove};
use crate::rt::BoxFuture;

/// How a layout is written for the user's own config.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Export {
    /// The compositor's own config language.
    Native,
    /// A Nix (home-manager) snippet.
    Nix,
}

/// How the compositor numbers workspaces: one row for all outputs, or a
/// range per output (hyprsplit, split-monitor-workspaces), where
/// Super+N reaches only the focused output's own range.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub enum WorkspaceScheme {
    #[default]
    Global,
    /// Output (connector) -> its first and last workspace.
    PerOutput(BTreeMap<String, (i64, i64)>),
}

pub trait DisplayBackend: Send + Sync + 'static {
    /// Every output, also the ones turned off.
    fn outputs(&self) -> BoxFuture<'static, anyhow::Result<Vec<Output>>>;
    /// Runs these settings now, until the compositor loads its config again.
    fn apply(&self, settings: Vec<OutputSetting>) -> BoxFuture<'static, anyhow::Result<()>>;
    /// Makes these settings what the compositor loads at its next start or
    /// reload (`outputs`: the outputs now, for their stable keys).
    fn keep(
        &self,
        settings: Vec<OutputSetting>,
        outputs: Vec<Output>,
    ) -> BoxFuture<'static, anyhow::Result<()>>;
    /// Whether the compositor loads what `keep` writes; `None` unknown.
    fn kept_loaded(&self) -> BoxFuture<'static, Option<bool>>;
    /// Puts workspaces on outputs.
    fn move_workspaces(&self, moves: Vec<WorkspaceMove>) -> BoxFuture<'static, anyhow::Result<()>>;
    /// How workspaces are numbered now (asked again when the outputs change).
    fn workspace_scheme(&self) -> BoxFuture<'static, WorkspaceScheme>;
    /// Puts windows on workspaces, and those workspaces on their outputs.
    fn move_windows(&self, moves: Vec<WindowMove>) -> BoxFuture<'static, anyhow::Result<()>>;
    /// The line the user adds to their compositor config so kept settings load.
    fn include_line(&self) -> String;
    /// The settings in the user's config language.
    fn export(&self, settings: &[OutputSetting], outputs: &[Output], how: Export) -> String;
}

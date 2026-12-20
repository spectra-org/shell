//! The display backend port (182): what the display domain
//! (crates/monitors) needs from a compositor. The Hyprland adapter lives in
//! crates/hyprland; a fake in the domain's tests.

use crate::model::{Output, OutputSetting, WorkspaceMove};
use crate::rt::BoxFuture;

/// How a layout is written for the user's own config.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Export {
    /// The compositor's own config language.
    Native,
    /// A Nix (home-manager) snippet.
    Nix,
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
    /// The line the user adds to their compositor config so kept settings load.
    fn include_line(&self) -> String;
    /// The settings in the user's config language.
    fn export(&self, settings: &[OutputSetting], outputs: &[Output], how: Export) -> String;
}

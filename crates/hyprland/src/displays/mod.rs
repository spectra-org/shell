//! The display backend port on Hyprland (182): reads `j/monitors all`,
//! applies `hl.monitor` rules through `eval`, keeps them in
//! `$XDG_STATE_HOME/spectra/displays.lua` (loaded by one line in
//! hyprland.lua) and moves workspaces.

pub mod parse;
pub mod rules;

use std::path::PathBuf;

use anyhow::bail;
use spectra_core::displays::{DisplayBackend, Export};
use spectra_core::model::{Output, OutputSetting, WorkspaceMove};
use spectra_core::rt::BoxFuture;

use crate::{ipc, lid};

pub struct HyprDisplays {
    /// The kept file.
    pub file: PathBuf,
}

/// Sends requests in order; the first that isn't `ok` is the error.
async fn requests(cmds: Vec<String>) -> anyhow::Result<()> {
    let dir = ipc::socket_dir()?;
    let mut failed = Vec::new();
    for cmd in cmds {
        let r = ipc::request_at(&dir, &cmd).await?;
        if r.trim() != "ok" {
            failed.push(format!("{cmd}: {}", r.trim()));
        }
    }
    if !failed.is_empty() {
        bail!("Hyprland refused {}", failed.join("; "));
    }
    Ok(())
}

impl DisplayBackend for HyprDisplays {
    fn outputs(&self) -> BoxFuture<'static, anyhow::Result<Vec<Output>>> {
        Box::pin(async { parse::outputs(&ipc::request("j/monitors all").await?) })
    }

    fn apply(&self, settings: Vec<OutputSetting>) -> BoxFuture<'static, anyhow::Result<()>> {
        let cmds = rules::ordered(&settings)
            .into_iter()
            .map(|s| format!("eval {}", rules::rule(&s.output, s)))
            .collect();
        Box::pin(requests(cmds))
    }

    fn keep(
        &self,
        settings: Vec<OutputSetting>,
        outputs: Vec<Output>,
    ) -> BoxFuture<'static, anyhow::Result<()>> {
        let file = self.file.clone();
        Box::pin(async move {
            spectra_core::fsutil::write_atomic(&file, &rules::file(&settings, &outputs))?;
            Ok(())
        })
    }

    fn kept_loaded(&self) -> BoxFuture<'static, Option<bool>> {
        Box::pin(async {
            let cmd = format!(
                "eval if {} == nil then error(\"spectra: displays.lua is not loaded\") end",
                rules::LOADED
            );
            let r = ipc::request(&cmd).await.ok()?;
            Some(r.trim() == "ok")
        })
    }

    fn move_workspaces(&self, moves: Vec<WorkspaceMove>) -> BoxFuture<'static, anyhow::Result<()>> {
        let cmds = moves
            .iter()
            .map(|m| lid::move_workspace(m.workspace, &m.monitor))
            .collect();
        Box::pin(requests(cmds))
    }

    fn include_line(&self) -> String {
        rules::include_line()
    }

    fn export(&self, settings: &[OutputSetting], outputs: &[Output], how: Export) -> String {
        match how {
            Export::Native => rules::lua_rules(settings, outputs),
            Export::Nix => rules::nix(settings, outputs),
        }
    }
}

//! `[launcher]`.

use std::collections::BTreeMap;

use anyhow::bail;
use serde::Deserialize;
use spectra_core::model::{LauncherLook, LauncherPosition, SuperTap};

use crate::commands::power::PowerAction;

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Exact desktop ids to hide from the launcher.
    pub hidden: Vec<String>,
    /// Argv prefix for terminal apps.
    pub terminal: Vec<String>,
    /// How the selection is drawn.
    pub look: LauncherLook,
    /// Where the launcher opens.
    pub position: LauncherPosition,
    /// Desktop ids that get a heart.
    pub favourites: Vec<String>,
    /// What starts the commands mode; `<prefix>wall ` the wallpapers.
    pub prefix: String,
    /// Power rows.
    pub power: PowerConfig,
    /// Own rows in the commands mode.
    pub commands: Vec<CustomCommand>,
    /// SUPER pressed and released alone toggles the launcher.
    pub super_tap: SuperTap,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            hidden: Vec::new(),
            terminal: vec!["kitty".into()],
            look: LauncherLook::default(),
            position: LauncherPosition::default(),
            favourites: Vec::new(),
            prefix: ">".into(),
            power: PowerConfig::default(),
            commands: Vec::new(),
            super_tap: SuperTap::default(),
        }
    }
}

/// `[launcher.power]`.
#[derive(Deserialize, Debug, Clone, PartialEq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct PowerConfig {
    /// Which rows, in this order. Hibernate and firmware also need logind's yes.
    pub actions: Vec<PowerAction>,
    /// Rows that count down first.
    pub confirm: Vec<PowerAction>,
    /// The countdown, 1-30 s.
    #[schemars(range(min = 1, max = 30))]
    pub countdown_s: u32,
    /// An argv per action instead of the default (a leading `~/` is the home).
    pub commands: BTreeMap<PowerAction, Vec<String>>,
}

impl Default for PowerConfig {
    fn default() -> Self {
        use PowerAction::*;
        Self {
            actions: vec![Lock, Suspend, Hibernate, Logout, Reboot, Shutdown, Firmware],
            confirm: vec![Hibernate, Logout, Reboot, Shutdown, Firmware],
            countdown_s: 5,
            commands: BTreeMap::new(),
        }
    }
}

/// `[[launcher.commands]]`: a row that runs `command` detached.
#[derive(Deserialize, Debug, Clone, PartialEq, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct CustomCommand {
    /// The row's title (not empty).
    pub name: String,
    /// The row's second line.
    #[serde(default)]
    pub description: String,
    /// A Material Symbols glyph name for the row.
    #[serde(default = "default_icon")]
    pub icon: String,
    /// The argv to run (not empty); a leading `~` or `~/` in a word is the
    /// home, as in a shell.
    pub command: Vec<String>,
    /// Counts down first, like the guarded power rows.
    #[serde(default)]
    pub dangerous: bool,
}

fn default_icon() -> String {
    "terminal".into()
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        if self.terminal.is_empty() {
            bail!("launcher.terminal must not be empty");
        }
        let p = &self.prefix;
        if p.is_empty()
            || p.chars().count() > 3
            || p.chars().any(|c| c.is_alphanumeric() || c.is_whitespace())
            || p.starts_with('=')
        {
            bail!("launcher.prefix must be 1-3 symbols, not starting with \"=\" (the calculator)");
        }
        if !(50..=2000).contains(&self.super_tap.hold_ms) {
            bail!("launcher.super_tap.hold_ms must be 50-2000");
        }
        let pw = &self.power;
        if !(1..=30).contains(&pw.countdown_s) {
            bail!("launcher.power.countdown_s must be 1-30");
        }
        for (i, a) in pw.actions.iter().enumerate() {
            if pw.actions[..i].contains(a) {
                bail!("launcher.power.actions lists {} twice", a.key());
            }
        }
        for (a, argv) in &pw.commands {
            if argv.is_empty() || argv[0].is_empty() {
                bail!("launcher.power.commands.{} must not be empty", a.key());
            }
        }
        for (i, c) in self.commands.iter().enumerate() {
            if c.name.trim().is_empty() {
                bail!("launcher.commands[{i}]: name must not be empty");
            }
            if c.command.is_empty() || c.command[0].is_empty() {
                bail!(
                    "launcher.commands[{i}] ({}): command must not be empty",
                    c.name
                );
            }
        }
        Ok(())
    }
}

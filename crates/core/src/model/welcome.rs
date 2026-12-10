//! The welcome on the first login (173): the daemon keeps whether it was
//! finished, reads the binds and runs the checks; the shell draws the steps.

use serde::{Deserialize, Serialize};

/// One of Spectra's globals that Hyprland seems not to bind.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
pub struct WelcomeKey {
    /// Without `spectra:` (`history`).
    pub name: String,
    pub label: String,
    /// The key docs/running.md suggests (`SUPER + N`); `None`: pick one.
    pub key: Option<String>,
    /// The `hl.bind` line to copy (with a `<key>` placeholder when `key`
    /// is `None`).
    pub line: String,
}

/// What the binds say: Hyprland's `j/binds`, by name only.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize)]
pub struct WelcomeKeys {
    /// `j/binds` answered.
    pub read: bool,
    /// How many of Spectra's globals are bound.
    pub bound: u32,
    /// The unbound ones, in the list's order.
    pub unbound: Vec<WelcomeKey>,
    /// Lua global binds without a `description`: their target can't be
    /// read, so a global listed as unbound may still be bound.
    pub opaque: u32,
}

/// A check's outcome.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum CheckStatus {
    /// Not run yet (the welcome runs them while open).
    #[default]
    Pending,
    Ok,
    /// Works, but not as expected (e.g. a portal that only starts on demand).
    Warn,
    Fail,
}

/// One row of the checks step.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
pub struct WelcomeCheck {
    /// `notifications`, `polkit`, `secrets`, `keyring`, `portal`,
    /// `portal-hyprland`, `session` or `extra:<n>`.
    pub id: String,
    pub label: String,
    pub status: CheckStatus,
    /// What was found, one short line.
    pub detail: String,
    /// A line to copy that fixes it; never run.
    pub fix: Option<String>,
    /// A help URL.
    pub help: Option<String>,
}

/// `state.welcome`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
pub struct WelcomeInfo {
    /// `[welcome] enable`: it shows by itself on a first login.
    pub enable: bool,
    /// welcome.json says it was finished (Done or Skip all).
    pub done: bool,
    /// It should show by itself now: on, not done, not closed this
    /// session, and no game, share or lock.
    pub due: bool,
    /// Bumped when `spectra welcome` or the launcher row asks to open it.
    pub open: u32,
    /// The steps finished or skipped last time (`vault`, `keys` …).
    pub skipped: Vec<String>,
    pub keys: WelcomeKeys,
    pub checks: Vec<WelcomeCheck>,
    /// Checks are running.
    pub checking: bool,
    /// `spectra-signed-in.target` was started this session.
    pub signed_in: bool,
}

impl Default for WelcomeInfo {
    fn default() -> Self {
        WelcomeInfo {
            enable: true,
            done: false,
            due: false,
            open: 0,
            skipped: Vec::new(),
            keys: WelcomeKeys::default(),
            checks: Vec::new(),
            checking: false,
            signed_in: false,
        }
    }
}

crate::part!(WelcomeInfo = "welcome");

/// What a `welcome` message asks.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum WelcomeOp {
    /// Open it (the CLI, the launcher row).
    Open,
    /// The shell shows it: read the binds and run the checks.
    Shown,
    /// Run the checks again.
    Check,
    /// Closed with Esc: not again by itself this session.
    Close,
    /// Finished: remember it, start the signed-in target.
    Done,
    /// Skip all: as `done`, every step left counts as skipped.
    Skip,
    /// Forget welcome.json (the CLI): it shows again on the next login.
    Reset,
}

/// Spectra's globals Hyprland binds, read from `j/binds` by the hyprland
/// feature; names without `spectra:`, never anything else of a bind.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct BoundGlobals {
    pub names: Vec<String>,
    /// Lua global binds without a description (their target is opaque).
    pub opaque: u32,
}

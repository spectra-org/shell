//! `state.nextcloud`: the sync at a glance, for the welcome and anything
//! else that reads the daemon's state. Counts and states only: no folder or
//! file names, paths, server or user ever reach the daemon; the shell's bar
//! entry reads those from the service itself (NextcloudLink).

use serde::{Deserialize, Serialize};
use spectra_nextcloud_core::{NextcloudState, PairState};

/// The sync service as the daemon sees it.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct NextcloudInfo {
    /// A service answers.
    pub connected: bool,
    /// `[sync] enable`: folders sync (off: only the account).
    pub sync: bool,
    /// The worst unpaused folder's state; `signin` while no login works.
    pub state: PairState,
    /// An account exists (signed in or not).
    pub account: bool,
    /// The account's login works.
    pub signed_in: bool,
    /// A sign-in is under way (the app's window shows its steps).
    pub signing_in: bool,
    pub folders: u32,
    pub paused: u32,
    /// Conflict copies over every folder.
    pub conflicts: u32,
    /// Folders in `error`.
    pub errors: u32,
    /// The latest good run of any folder (Unix seconds).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub last_sync: Option<u64>,
}

impl NextcloudInfo {
    /// The summary of a service's `state` (connected).
    pub fn of(s: &NextcloudState) -> Self {
        let n = |f: &dyn Fn(&spectra_nextcloud_core::FolderState) -> bool| {
            s.folders.iter().filter(|x| f(x)).count() as u32
        };
        let account = s.account.as_ref();
        Self {
            connected: true,
            sync: s.enabled,
            state: s.state,
            account: account.is_some(),
            signed_in: account.is_some_and(|a| a.view.login == "ok"),
            signing_in: s.signin.is_some(),
            folders: s.folders.len() as u32,
            paused: n(&|f| f.paused),
            conflicts: s.folders.iter().map(|f| f.conflicts.len() as u32).sum(),
            errors: n(&|f| f.state == PairState::Error),
            last_sync: s.folders.iter().filter_map(|f| f.last_sync).max(),
        }
    }
}

/// `state.nextcloud`: `null` while the app is off or not installed (the
/// welcome's step shows only once it is there).
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(transparent)]
pub struct NextcloudPart(pub Option<NextcloudInfo>);

spectra_core::part!(NextcloudPart = "nextcloud");

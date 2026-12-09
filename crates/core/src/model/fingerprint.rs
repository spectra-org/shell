//! The fingerprint window (171, FE1 + FH1): enrolling and removing fingers
//! over fprintd. The daemon talks to fprintd; the shell draws this part.

use serde::{Deserialize, Serialize};

/// What fprintd answered about the reader.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
#[serde(rename_all = "kebab-case")]
pub enum EnrollReader {
    /// Not asked yet (the window asks when it opens).
    #[default]
    Unknown,
    /// No fprintd on the system bus.
    NoFprintd,
    /// fprintd runs, without a reader.
    None,
    /// A default reader.
    Ready,
}

/// Why the window can't go on.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "kebab-case")]
pub enum EnrollError {
    /// Another program has the reader claimed (`AlreadyInUse`).
    Busy,
    /// polkit said no (`PermissionDenied`): no agent, or a dismissed prompt.
    Permission,
    /// `enroll-duplicate`: the print is already enrolled.
    Duplicate,
    /// `enroll-data-full`: the reader's storage is full.
    DataFull,
    /// `enroll-disconnected`.
    Disconnected,
    /// `enroll-failed`, `enroll-unknown-error` or a failed call.
    Failed,
}

/// One enrolled finger.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
pub struct EnrolledFinger {
    /// fprintd's name (`right-index-finger`).
    pub finger: String,
    /// When Spectra enrolled it (unix seconds); `None`: before Spectra
    /// kept dates, or with another tool (fprintd keeps none).
    pub added: Option<u64>,
}

/// An enroll in progress or just ended.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize)]
pub struct EnrollProgress {
    pub finger: String,
    /// Stages passed.
    pub stage: u32,
    /// `num-enroll-stages` (0 until the reader is claimed).
    pub stages: u32,
    /// The last status without `enroll-`: `stage-passed`, a retry hint
    /// (`retry-scan`, `swipe-too-short`, `too-fast`, `finger-not-centered`,
    /// `remove-and-retry`), `completed`; "" before the first.
    pub hint: String,
    /// Bumped with every status, so the same hint twice tints again.
    pub hints: u32,
    /// `enroll-completed`: the finger is added.
    pub done: bool,
}

/// `state.fingerprint`.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize)]
pub struct FingerprintEnroll {
    /// `[fingerprint] enable`: the window, its launcher row and shortcut.
    pub enable: bool,
    /// Bumped when `spectra fingerprint` asks the shell to open the window.
    pub open: u32,
    /// The finger `spectra fingerprint enroll <finger>` opens at.
    pub open_finger: Option<String>,
    /// Bumped with every answer to a `refresh` (the CLI waits for it).
    pub rev: u32,
    pub reader: EnrollReader,
    /// The reader's name.
    pub device: String,
    /// `press` or `swipe` (the hints' wording).
    pub scan_type: String,
    pub fingers: Vec<EnrolledFinger>,
    pub enroll: Option<EnrollProgress>,
    pub error: Option<EnrollError>,
    /// A call to fprintd is under way (a polkit prompt may be up).
    pub working: bool,
}

crate::part!(FingerprintEnroll = "fingerprint");

/// What a `fingerprint` message asks.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum FingerprintOp {
    /// Open the window (the CLI); `finger`: at its scan.
    Open,
    /// Ask fprintd for the reader and the fingers (the window opened).
    Refresh,
    /// Claim the reader and enroll `finger`.
    Enroll,
    /// Stop an enroll and release the reader.
    Stop,
    /// Remove `finger`.
    Delete,
    /// Remove every finger.
    DeleteAll,
    /// The window closed: stop, release, forget the error.
    Close,
}

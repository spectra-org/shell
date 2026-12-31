//! `pairing@1`: a Bluetooth pairing through Spectra's own BlueZ agent. Its
//! questions (a code to confirm, a PIN or passkey to enter) are events and
//! the state; the answers are commands.

use serde::{Deserialize, Serialize};
use spectra_router::{Contract, Kind};

pub struct Pairing;

impl Contract for Pairing {
    const ID: &'static str = "pairing@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "A Bluetooth pairing through Spectra's agent: its step and code; pair a device, answer its question.";
    type State = State;
    type Command = Command;
    type Event = Event;
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// The pairing under way (one at a time), or a failed one for a few
    /// seconds.
    pub pairing: Option<Current>,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Current {
    /// The device's BlueZ object path (bluetooth@1's `path`).
    pub device: String,
    pub step: Step,
    /// The six-digit code to compare or to type on the device.
    pub passkey: Option<u32>,
    /// BlueZ's error name once it failed (`AuthenticationFailed`).
    pub error: Option<String>,
}

#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Step {
    /// BlueZ is pairing; no question yet.
    #[default]
    Working,
    /// Does the device show `passkey`? `answer` accepts or declines.
    Confirm,
    /// Type `passkey` on the device (a keyboard), then Enter.
    Display,
    /// Enter the device's PIN (a legacy device; often 0000): `answer` with it.
    Pin,
    /// Enter the six-digit code the device shows: `answer` with it.
    Passkey,
    /// It failed (`error`).
    Failed,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Pair `device` (a BlueZ object path), then trust and connect it; an
    /// error while another pairing runs.
    Pair { device: String },
    /// Answers the open question: `accept` false declines and cancels the
    /// pairing; `pin` is the PIN or passkey entered (empty for a code to
    /// confirm).
    Answer { accept: bool, pin: String },
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "data", rename_all = "snake_case")]
pub enum Event {
    /// The agent asks something (also the state's step).
    Asked(Asked),
    /// The pairing ended: `error` null when the device is paired.
    Ended(Ended),
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Asked {
    pub device: String,
    pub step: Step,
    pub passkey: Option<u32>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Ended {
    pub device: String,
    pub error: Option<String>,
}

pub const FAKES: &[(&str, &str)] = &[
    ("idle", include_str!("fakes/idle.json")),
    ("confirm", include_str!("fakes/confirm.json")),
    ("display", include_str!("fakes/display.json")),
    ("pin", include_str!("fakes/pin.json")),
    ("failed", include_str!("fakes/failed.json")),
];

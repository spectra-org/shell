//! `privacy@1`: what is shared or recorded now and what the share hides.
//! App names only; never window titles or track data (009).

use serde::{Deserialize, Serialize};
use spectra_router::{Contract, Kind};

pub struct Privacy;

impl Contract for Privacy {
    const ID: &'static str = "privacy@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str =
        "What is shared or recorded now and what the share hides; block the microphone.";
    type State = State;
    type Command = Command;
    type Event = Event;
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// The sharing mode is on.
    pub sharing: bool,
    /// Something is shown during the share.
    pub shown: bool,
    /// The groups hidden now (`music`, `notifications`, …).
    pub hidden: Vec<String>,
    /// Apps recording the microphone.
    pub mic_apps: Vec<String>,
    pub mic_blocked: bool,
    /// Apps with the camera open.
    pub camera_apps: Vec<String>,
    /// The shared workspaces per monitor.
    pub marks: Vec<Marks>,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Marks {
    pub monitor: String,
    pub mark: Mark,
    pub ids: Vec<i64>,
    /// Without `special:`.
    pub specials: Vec<String>,
    /// The share indicator there: `chip`, `tab`, `bar`, empty for none.
    #[serde(default)]
    pub look: String,
}

#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Mark {
    #[default]
    Encase,
    Tint,
    Dot,
    None,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Mutes every input source, or puts them back.
    SetMicBlocked { blocked: bool },
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "data", rename_all = "snake_case")]
pub enum Event {
    Started(Change),
    Stopped(Change),
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
pub struct Change {
    pub what: What,
    /// The apps that came or went (none for the share).
    pub apps: Vec<String>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum What {
    Share,
    Mic,
    Camera,
}

pub const FAKES: &[(&str, &str)] = &[
    ("idle", include_str!("fakes/idle.json")),
    ("mic", include_str!("fakes/mic.json")),
    ("blocked", include_str!("fakes/blocked.json")),
    ("blocked-used", include_str!("fakes/blocked-used.json")),
    ("camera-mic", include_str!("fakes/camera-mic.json")),
    ("share", include_str!("fakes/share.json")),
];

//! `audio@1`: the audio devices, the default output and input with their
//! volume and mute, and the apps' streams.

use serde::{Deserialize, Serialize};
use spectra_router::contract::Never;
use spectra_router::{Contract, Kind};

pub struct Audio;

impl Contract for Audio {
    const ID: &'static str = "audio@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "The outputs and inputs, the default ones with their volume and mute, the apps' streams; set the volume, mute and the defaults.";
    type State = State;
    type Command = Command;
    type Event = Never;
}

/// Everything an audio item, mixer or OSD draws.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// The outputs (sinks) in the server's order: devices, not streams.
    pub sinks: Vec<Device>,
    /// The inputs (sources), the same way.
    pub sources: Vec<Device>,
    /// The default output's id, also while it is not ready.
    pub default_sink: Option<u32>,
    pub default_source: Option<u32>,
    /// The default output's level.
    pub output: Level,
    /// The default input's level.
    pub input: Level,
    /// The apps playing or recording: their app name only, never a media
    /// title.
    pub streams: Vec<Stream>,
}

/// One output or input device.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Device {
    /// The server's id (changes when the device comes back).
    pub id: u32,
    /// The stable node name (config keys such as `skip` and `icons` use it).
    pub name: String,
    /// What to show: its description, else its name.
    pub label: String,
    /// Its form, from the device's own hints.
    pub form: Form,
}

/// What a device is, for its symbol.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Form {
    #[default]
    Speaker,
    Headphones,
    Tv,
}

/// A default device's level; all zero while it is not ready.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Level {
    /// It exists and its volume can be read and set.
    pub ready: bool,
    /// 0 is silent, 1 is 100 %; may be above 1.
    #[schemars(range(min = 0.0))]
    pub volume: f64,
    pub muted: bool,
}

/// One app's stream.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Stream {
    pub id: u32,
    pub app: String,
    /// It records (a microphone) rather than plays.
    pub input: bool,
    #[schemars(range(min = 0.0))]
    pub volume: f64,
    pub muted: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// The default output's (or with `input`, input's) volume; the caller
    /// keeps its own maximum.
    SetVolume {
        input: bool,
        #[schemars(range(min = 0.0))]
        volume: f64,
    },
    /// Moves the volume by `delta`, clamped to 0..`max` (a volume above
    /// `max` drops to it) and rounded to 1/1000 so steps don't drift;
    /// `unmute` first, as a volume key does.
    ChangeVolume {
        input: bool,
        delta: f64,
        max: f64,
        unmute: bool,
    },
    SetMuted {
        input: bool,
        muted: bool,
    },
    /// Makes device `id` the default output (or input); the server moves
    /// the streams as far as it does by itself.
    SetDefault {
        input: bool,
        id: u32,
    },
}

pub const FAKES: &[(&str, &str)] = &[
    ("default", include_str!("fakes/default.json")),
    ("muted", include_str!("fakes/muted.json")),
    ("no-devices", include_str!("fakes/no-devices.json")),
    ("apps", include_str!("fakes/apps.json")),
    ("headset", include_str!("fakes/headset.json")),
];

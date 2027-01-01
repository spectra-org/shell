//! `level@1`: values the user changes and wants to see (volume, brightness).
//! Every provider publishes its levels; the OSD draws them all the same way.

use serde::{Deserialize, Serialize};
use spectra_router::{Contract, Kind};

pub struct Level;

impl Contract for Level {
    const ID: &'static str = "level@1";
    const KIND: Kind = Kind::Many;
    const ABOUT: &'static str = "Levels such as volume and brightness: set, step or toggle them; `show` says the user changed one.";
    type State = State;
    type Command = Command;
    type Event = Event;
}

/// One provider's levels.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    pub levels: Vec<Item>,
}

/// One level.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Item {
    /// What a slot names: `volume`, or `brightness:DP-1` (slot `brightness`).
    pub id: String,
    /// A Material Symbols name.
    pub icon: String,
    /// 0 to 1 (a volume may go above); null for none.
    #[schemars(range(min = 0.0))]
    pub value: Option<f64>,
    /// Muted or switched off.
    pub off: bool,
    /// A click toggles it.
    pub toggles: bool,
    /// Its name, shown beside it; empty for none.
    pub label: String,
    /// The screen (port) it belongs to; null for none.
    pub monitor: Option<String>,
    /// How many steps it has; null when continuous.
    pub steps: Option<u32>,
    pub tone: Tone,
}

/// Which accent colour it takes.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Tone {
    #[default]
    Primary,
    Secondary,
    Tertiary,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Sets the level.
    Set {
        id: String,
        #[schemars(range(min = 0.0))]
        value: f64,
    },
    /// One wheel notch: `dir` 1 up, -1 down.
    Step { id: String, dir: i32 },
    /// Mutes or unmutes.
    Toggle { id: String },
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "data", rename_all = "snake_case")]
pub enum Event {
    /// The user changed this level.
    Show { id: String },
}

pub const FAKES: &[(&str, &str)] = &[
    ("default", include_str!("fakes/default.json")),
    ("muted", include_str!("fakes/muted.json")),
    ("laptop", include_str!("fakes/laptop.json")),
    ("empty", include_str!("fakes/empty.json")),
];

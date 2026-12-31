//! `brightness@1`: the controllable monitors' brightness and the keyboard
//! backlight.

use serde::{Deserialize, Serialize};
use spectra_router::contract::Never;
use spectra_router::{Contract, Kind};

pub struct Brightness;

impl Contract for Brightness {
    const ID: &'static str = "brightness@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "The brightness of each controllable monitor and of the keyboard backlight; set or step them, run a brightness key.";
    type State = State;
    type Command = Command;
    type Event = Never;
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// The controllable monitors, by name; empty while there is none.
    pub monitors: Vec<Screen>,
    pub keyboard: Keyboard,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Screen {
    /// The monitor's port (`DP-1`, `eDP-1`).
    pub name: String,
    #[schemars(range(min = 0, max = 100))]
    pub percent: u8,
}

/// The keyboard backlight in its own steps.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "camelCase")]
pub struct Keyboard {
    pub level: u32,
    /// 0 without a keyboard backlight.
    pub max: u32,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// A monitor's (null: every controllable monitor's) brightness.
    Set {
        monitor: Option<String>,
        #[schemars(range(min = 0, max = 100))]
        percent: u8,
    },
    /// Moves it by `steps` times `[brightness] step_percent`.
    Step { monitor: Option<String>, steps: i32 },
    /// A brightness key with the pointer on monitor `focused` (null: not
    /// known): `[brightness] keys` picks the screens.
    Key { focused: Option<String>, steps: i32 },
    /// The keyboard backlight to a level (clamped to its maximum).
    SetKeyboard { level: u32 },
    /// Moves the keyboard backlight by `steps` of its own.
    StepKeyboard { steps: i32 },
}

pub const FAKES: &[(&str, &str)] = &[
    ("desktop", include_str!("fakes/desktop.json")),
    ("laptop", include_str!("fakes/laptop.json")),
    ("none", include_str!("fakes/none.json")),
];

//! `radios@1`: the rfkill switches of Wi-Fi and Bluetooth.

use serde::{Deserialize, Serialize};
use spectra_router::contract::Never;
use spectra_router::{Contract, Kind};

pub struct Radios;

impl Contract for Radios {
    const ID: &'static str = "radios@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "The rfkill switches of Wi-Fi and Bluetooth: present, soft- and hard-blocked; lift or set one radio's block, or all of them (airplane mode).";
    type State = State;
    type Command = Command;
    type Event = Never;
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// /dev/rfkill is readable (else every radio reads as absent).
    pub rfkill: bool,
    pub wifi: Radio,
    pub bluetooth: Radio,
    /// Airplane mode: on once every radio is soft-blocked, off once none is;
    /// in between it stays (one radio turned back on during a flight).
    #[serde(default)]
    pub airplane: bool,
}

/// All switches of one kind of radio.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "camelCase")]
pub struct Radio {
    pub present: bool,
    /// Blocked by software (airplane mode, `rfkill block`).
    pub soft: bool,
    /// Blocked by a hardware switch or the firmware: nothing here lifts it.
    pub hard: bool,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum Which {
    Wifi,
    Bluetooth,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Soft-block (or unblock) every switch of one radio.
    Block { radio: Which, blocked: bool },
    /// Airplane mode on (every radio soft-blocked) or off (every one
    /// unblocked); refused without rfkill.
    SetAirplane { on: bool },
}

pub const FAKES: &[(&str, &str)] = &[
    ("on", include_str!("fakes/on.json")),
    ("airplane", include_str!("fakes/airplane.json")),
];

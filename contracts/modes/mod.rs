//! `modes@1`: the daemon's modes (gaming, sharing, locked, your own), which
//! are on, which are forced, and why; switch one on, off or back to auto.

use serde::{Deserialize, Serialize};
use spectra_router::contract::Never;
use spectra_router::{Contract, Kind};

pub struct Modes;

impl Contract for Modes {
    const ID: &'static str = "modes@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "The modes (gaming, sharing, locked, your own): which are on, forced or automatic, and why; switch one on, off or back to auto.";
    type State = State;
    type Command = Command;
    type Event = Never;
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// Every listed mode, on or not, presets first. Helper modes
    /// (`hidden`) are left out.
    pub modes: Vec<Mode>,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Mode {
    /// `gaming`, `sharing`, `locked` or a `[modes.<name>]`.
    pub name: String,
    pub on: bool,
    /// `auto`, or forced on or off.
    pub setting: Setting,
    /// It can be switched (`locked` follows the lock screen only).
    pub switchable: bool,
    /// Why it is on or off, in words; empty for a mode at rest.
    pub reason: String,
}

/// Who decides whether a mode is on.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Setting {
    /// Its condition does.
    #[default]
    Auto,
    On,
    Off,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Forces a mode on or off, or hands it back to its condition (`auto`),
    /// like `spectra mode <name> on|off|auto`.
    Set { mode: String, setting: Setting },
}

pub const FAKES: &[(&str, &str)] = &[
    ("quiet", include_str!("fakes/quiet.json")),
    ("gaming", include_str!("fakes/gaming.json")),
    ("sharing", include_str!("fakes/sharing.json")),
];

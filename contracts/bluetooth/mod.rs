//! `bluetooth@1`: the Bluetooth adapter and its devices, as the shell's
//! popout and settings page show them. Pairing is `pairing@1`'s.

use serde::{Deserialize, Serialize};
use spectra_router::contract::Never;
use spectra_router::{Contract, Kind};

pub struct Bluetooth;

impl Contract for Bluetooth {
    const ID: &'static str = "bluetooth@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "The Bluetooth adapter and its devices: on or off, searching, paired and found devices; power, discovery, connect, disconnect, forget.";
    type State = State;
    type Command = Command;
    type Event = Never;
}

/// Everything a Bluetooth item, popout or page draws.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// An adapter exists, or rfkill still knows the radio (a blocked chip
    /// may leave BlueZ).
    pub present: bool,
    /// Powered and not soft-blocked by rfkill.
    pub enabled: bool,
    /// The adapter searches for new devices.
    pub discovering: bool,
    /// The paired devices, connected ones first.
    pub paired: Vec<Device>,
    /// Devices in reach that are not paired, named ones first.
    pub found: Vec<Device>,
}

/// One device.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Device {
    /// Its BlueZ object path (`/org/bluez/hci0/dev_…`): the id commands take.
    pub path: String,
    /// Its name, else its device name.
    pub name: String,
    /// BlueZ's icon name (`audio-headphones`, `input-keyboard`, …); the
    /// design picks a glyph for it.
    pub icon: String,
    pub connected: bool,
    pub connecting: bool,
    /// Its battery in percent, -1 when unknown.
    #[schemars(range(min = -1, max = 100))]
    pub battery: i32,
    /// It has a name of its own, not just its address.
    pub named: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Bluetooth on or off; on also lifts rfkill's Bluetooth block (airplane
    /// mode stays).
    SetEnabled {
        on: bool,
    },
    /// Search for new devices while `on` (a popout or page is open).
    Discover {
        on: bool,
    },
    /// Connect a paired device (`path`).
    Connect {
        device: String,
    },
    Disconnect {
        device: String,
    },
    /// Forget a paired device (BlueZ removes it).
    Forget {
        device: String,
    },
}

pub const FAKES: &[(&str, &str)] = &[
    ("main", include_str!("fakes/main.json")),
    ("idle", include_str!("fakes/idle.json")),
    ("connecting", include_str!("fakes/connecting.json")),
    ("off", include_str!("fakes/off.json")),
    ("no-adapter", include_str!("fakes/no-adapter.json")),
];

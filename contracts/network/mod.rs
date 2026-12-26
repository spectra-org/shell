//! `network@1`: Wi-Fi and the wired link, as the shell's Wi-Fi view shows them.

use serde::{Deserialize, Serialize};
use spectra_router::{Contract, Kind};

pub struct Network;

impl Contract for Network {
    const ID: &'static str = "network@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "Wi-Fi and the wired link: the networks in range, the current one, connectivity; connect, forget, scan, Wi-Fi on and off.";
    type State = State;
    type Command = Command;
    type Event = Event;
}

/// Everything a Wi-Fi item, panel or page draws.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// A Wi-Fi device exists.
    pub present: bool,
    /// Wi-Fi is on: NetworkManager's switch, and no rfkill soft block.
    pub enabled: bool,
    /// No hardware switch or firmware blocks Wi-Fi.
    pub hardware: bool,
    pub connectivity: Connectivity,
    /// The wired link, when one is connected.
    pub wired: Option<Wired>,
    /// NetworkManager scans (while a panel is open).
    pub scanning: bool,
    /// The network connected or connecting now.
    pub current: Option<Wifi>,
    /// Every other network: saved ones in range first, then by signal;
    /// saved ones out of range (signal 0) last.
    pub networks: Vec<Wifi>,
    /// The last failed connection; cleared by the next `connect`.
    pub failed: Option<Failed>,
}

/// NetworkManager's connectivity check.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Connectivity {
    Full,
    Limited,
    /// A captive portal wants a sign-in.
    Portal,
    None,
    #[default]
    Unknown,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Wired {
    /// Link speed in Mb/s (0: unknown).
    pub speed: u32,
}

/// One Wi-Fi network (an SSID).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Wifi {
    pub name: String,
    /// 0 to 1.
    #[schemars(range(min = 0.0, max = 1.0))]
    pub signal: f64,
    /// Needs a password (not open or OWE).
    pub secure: bool,
    /// Saved in NetworkManager.
    pub known: bool,
    pub connecting: bool,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Failed {
    pub name: String,
    /// It failed for the password (no secrets, an auth timeout).
    pub wrong_password: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Wi-Fi on or off; on also lifts rfkill's Wi-Fi block (airplane mode stays).
    SetEnabled { on: bool },
    /// Scan while `on` (a panel is open).
    Scan { on: bool },
    /// A saved or open network; `psk` for a new secured one (empty
    /// otherwise). The password goes to NetworkManager only.
    Connect { name: String, psk: String },
    /// Leave a network.
    Disconnect { name: String },
    /// Forget a saved network.
    Forget { name: String },
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "data", rename_all = "snake_case")]
pub enum Event {
    /// A connection failed (also set as `failed` in the state).
    ConnectionFailed(Failed),
}

/// The fakes (`fakes/<scenario>.json`).
pub const FAKES: &[(&str, &str)] = &[
    ("connected", include_str!("fakes/connected.json")),
    ("no-wifi", include_str!("fakes/no-wifi.json")),
    ("disabled", include_str!("fakes/disabled.json")),
    ("scanning", include_str!("fakes/scanning.json")),
    ("wrong-password", include_str!("fakes/wrong-password.json")),
    ("weak", include_str!("fakes/weak.json")),
    ("connecting", include_str!("fakes/connecting.json")),
    ("limited", include_str!("fakes/limited.json")),
    ("eth", include_str!("fakes/eth.json")),
    ("offline", include_str!("fakes/offline.json")),
    ("forget", include_str!("fakes/forget.json")),
    ("air", include_str!("fakes/air.json")),
];

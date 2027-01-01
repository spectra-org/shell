//! `power@1`: the laptop battery, the other batteries UPower knows, the
//! power profile, and the power actions.

use serde::{Deserialize, Serialize};
use spectra_router::contract::Never;
use spectra_router::{Contract, Kind};

pub struct Power;

impl Contract for Power {
    const ID: &'static str = "power@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "The laptop battery (charge, time left, on AC), the other batteries, the power profile; switch the profile, suspend, hibernate, power off or reboot.";
    type State = State;
    type Command = Command;
    type Event = Never;
}

/// Without UPower or a battery `present` is false; without
/// power-profiles-daemon `profiles` is empty. A machine with no battery
/// still provides the contract.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// UPower answers (peripherals may report a charge without a laptop
    /// battery).
    pub upower: bool,
    /// A laptop battery is there.
    pub present: bool,
    /// 0-100.
    #[schemars(range(max = 100))]
    pub percent: u8,
    pub charge: Charge,
    /// Running on the battery, not on AC.
    pub on_battery: bool,
    /// Seconds to empty while discharging, to full while charging; 0
    /// unknown.
    pub time_left_s: u64,
    /// The draw in watts; null unknown.
    pub rate_w: Option<f64>,
    /// `[power] low` and `critical` (percent), for the colours.
    pub low: u8,
    pub critical: u8,
    /// The laptop battery's Material Symbols glyph, the same as the bar
    /// item's; empty without a battery.
    #[serde(default)]
    pub glyph: String,
    /// Low or critical (only while on the battery).
    #[serde(default)]
    pub level: Level,
    /// Every battery UPower lists: the laptop's and the wireless
    /// peripherals'.
    pub batteries: Vec<Battery>,
    /// The active power profile; empty without power-profiles-daemon.
    pub profile: String,
    /// The profiles on offer, in the daemon's order.
    pub profiles: Vec<String>,
    /// Why performance is limited (lap, heat); null when it is not.
    pub degraded: Option<String>,
}

/// What a battery does now.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Charge {
    Charging,
    Discharging,
    /// Fully charged on AC.
    Full,
    /// On AC but not charging (a charge limit holds it).
    Pending,
    #[default]
    Unknown,
}

/// How low the laptop battery is, by `low` and `critical`.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Level {
    #[default]
    Normal,
    Low,
    Critical,
}

/// What a battery belongs to.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Device {
    #[default]
    Laptop,
    Mouse,
    Keyboard,
    Headset,
    Gamepad,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Battery {
    pub device: Device,
    /// The model name; empty when unknown.
    pub name: String,
    /// 0-100.
    #[schemars(range(max = 100))]
    pub percent: u8,
    pub charge: Charge,
    /// Seconds to empty or to full; 0 unknown.
    pub time_left_s: u64,
}

/// A power action of the machine.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum Action {
    Suspend,
    Hibernate,
    PowerOff,
    Reboot,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Switches the power profile (one of `profiles`).
    SetProfile { profile: String },
    /// Suspends, hibernates, powers off or reboots the machine, through
    /// logind.
    Act { action: Action },
}

pub const FAKES: &[(&str, &str)] = &[
    ("discharging", include_str!("fakes/discharging.json")),
    ("charging", include_str!("fakes/charging.json")),
    ("critical", include_str!("fakes/critical.json")),
    ("desktop", include_str!("fakes/desktop.json")),
];

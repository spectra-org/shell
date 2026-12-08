use serde::{Deserialize, Serialize};

/// What the battery does now (UPower's DisplayDevice state).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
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

/// The laptop battery and the power profile (`state.power`). Without
/// UPower or a battery `present` is false; without power-profiles-daemon
/// `profiles` is empty.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PowerInfo {
    /// A laptop battery is there.
    pub present: bool,
    /// UPower answers on the system bus (peripherals may report a charge
    /// even without a laptop battery).
    pub upower: bool,
    /// 0-100.
    pub percent: u8,
    pub charge: Charge,
    /// Running on the battery (UPower's OnBattery).
    pub on_battery: bool,
    /// Seconds to empty while discharging, to full while charging; 0 unknown.
    pub time_left_s: u64,
    /// The draw in watts (UPower's EnergyRate); `None` unknown.
    pub rate_w: Option<f64>,
    /// The active power profile ("" without power-profiles-daemon).
    pub profile: String,
    /// The profiles power-profiles-daemon offers, in its order.
    pub profiles: Vec<String>,
    /// Why performance is degraded (lap, heat), as power-profiles-daemon says.
    pub degraded: Option<String>,
    /// The laptop lid is closed (logind's LidClosed; false without a lid).
    pub lid_closed: bool,
    /// `[power] low` and `critical` (percent), for the entry's colours.
    pub low: u8,
    pub critical: u8,
    /// Battery mode holds: on the battery with `[power.battery_mode]` on.
    /// The stats panel samples slower, the shell calms its motion.
    #[serde(default)]
    pub battery_mode: bool,
}

impl Default for PowerInfo {
    fn default() -> Self {
        PowerInfo {
            present: false,
            upower: false,
            percent: 0,
            charge: Charge::Unknown,
            on_battery: false,
            time_left_s: 0,
            rate_w: None,
            profile: String::new(),
            profiles: Vec::new(),
            degraded: None,
            lid_closed: false,
            low: 15,
            critical: 5,
            battery_mode: false,
        }
    }
}

crate::part!(PowerInfo = "power");

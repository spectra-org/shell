use serde::{Deserialize, Serialize};

/// One kind of radio's rfkill switches (all Wi-Fi cards, all Bluetooth
/// adapters): any switch there, any soft-blocked, any hard-blocked.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct RadioBlock {
    pub present: bool,
    /// Blocked by software (airplane mode, `rfkill block`).
    pub soft: bool,
    /// Blocked by a hardware switch or the firmware: nothing here can lift it.
    pub hard: bool,
}

/// A Bluetooth pairing through Spectra's BlueZ agent, step by step.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum PairStep {
    /// BlueZ is pairing; no question yet.
    Working,
    /// Numeric comparison: does the device show `passkey`? (yes/no)
    Confirm,
    /// Type `passkey` on the device (a keyboard), then Enter.
    Display,
    /// It failed (`error`); cleared after a few seconds.
    Failed,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Pairing {
    /// The device's BlueZ object path (Quickshell's `dbusPath`).
    pub device: String,
    pub step: PairStep,
    /// The six-digit code to compare or type.
    pub passkey: Option<u32>,
    pub error: Option<String>,
}

/// Airplane mode and the radios' rfkill state (`state.radios`, 166 AP1),
/// and a Bluetooth pairing in progress (BT1). Wi-Fi and Bluetooth
/// themselves (networks, devices) are the shell's, from NetworkManager and
/// BlueZ through Quickshell.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct RadiosInfo {
    /// /dev/rfkill is readable: airplane mode can be switched.
    pub rfkill: bool,
    /// Airplane mode is on: switched on here (or every radio was blocked
    /// when the daemon started); stays on when one radio comes back on.
    pub airplane: bool,
    pub wifi: RadioBlock,
    pub bluetooth: RadioBlock,
    pub pairing: Option<Pairing>,
}

crate::part!(RadiosInfo = "radios");

/// The keyboard backlight (`state.kbd_backlight`, 166 KB): its steps,
/// `max` 0 without one.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct KbdBacklight {
    /// 0..=max.
    pub level: u32,
    pub max: u32,
}

crate::part!(KbdBacklight = "kbd_backlight");

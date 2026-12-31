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

/// Airplane mode and the radios' rfkill state (`state.radios`, 166 AP1).
/// Wi-Fi, Bluetooth and pairing are nodes (network@1, bluetooth@1,
/// pairing@1).
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct RadiosInfo {
    /// /dev/rfkill is readable: airplane mode can be switched.
    pub rfkill: bool,
    /// Airplane mode is on: switched on here (or every radio was blocked
    /// when the daemon started); stays on when one radio comes back on.
    pub airplane: bool,
    pub wifi: RadioBlock,
    pub bluetooth: RadioBlock,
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

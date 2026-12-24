use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

/// What the lockscreen shows on one monitor.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct LockView {
    pub entries: Vec<String>,
    pub background: String,
    pub color: String,
    pub blur: u32,
}

impl Default for LockView {
    fn default() -> Self {
        LockView {
            entries: ["clock", "date", "password"].map(String::from).to_vec(),
            background: "wallpaper".into(),
            color: "#000000".into(),
            blur: 32,
        }
    }
}

/// What the lock fades in from and the unlock fades out to.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum LockFade {
    Black,
    Desktop,
}

/// How the lock and unlock move.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum LockMotion {
    /// The desktop blurs and dims into the lock (default).
    Blur,
    /// The desktop shrinks back, the lock slides up.
    Push,
}

/// The lock's layout: split (clock and field left, a dashboard of
/// cards on the right edge), the only one.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum LockLayout {
    Split,
}

impl<'de> Deserialize<'de> for LockLayout {
    fn deserialize<D: serde::Deserializer<'de>>(d: D) -> Result<Self, D::Error> {
        match String::deserialize(d)?.as_str() {
            "split" => Ok(Self::Split),
            // Removed (126): the lock has one layout.
            "column" => Err(serde::de::Error::custom(
                "layout = \"column\" was removed: the lock has one layout, \"split\" (leave `layout` out)",
            )),
            other => Err(serde::de::Error::unknown_variant(other, &["split"])),
        }
    }
}

/// How lock entries are drawn: cards or chips.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum LockWidgets {
    Cards,
    Chips,
}

/// How the lock's battery entry looks.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum LockBatteryLook {
    /// A "Devices" card like weather and media: the laptop as the hero, a
    /// row with a level bar per device, away ones dimmed with their last charge.
    #[default]
    Devices,
    /// A "Power" card: the laptop as the hero, a ring per device.
    Power,
}

/// `[lock.battery]`: the battery and devices entry.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(default, deny_unknown_fields)]
pub struct LockBattery {
    /// `devices` (a Devices card with a row per device, default) or `power`
    /// (a Power card with a ring per device).
    pub look: LockBatteryLook,
}

/// How much a lock entry says while locked.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum LockPrivacy {
    /// Not shown.
    Hidden,
    /// That something is there, no names (a count, "Playing").
    Glance,
    /// Titles and names (never notification text).
    Full,
}

/// Lock entries that take a privacy level, with their defaults.
pub const LOCK_PRIVACY_DEFAULTS: [(&str, LockPrivacy); 5] = [
    ("media", LockPrivacy::Full),
    ("weather", LockPrivacy::Full),
    ("calendar", LockPrivacy::Full),
    ("notifications", LockPrivacy::Glance),
    ("battery", LockPrivacy::Full),
];

/// The default privacy map: every privacy entry at its default.
pub fn lock_privacy_defaults() -> BTreeMap<String, LockPrivacy> {
    LOCK_PRIVACY_DEFAULTS
        .iter()
        .map(|(k, v)| (k.to_string(), *v))
        .collect()
}

/// Lockscreen configuration: the default view plus per-monitor overrides.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct LockInfo {
    pub enable: bool,
    pub default: LockView,
    pub monitors: BTreeMap<String, LockView>,
    pub input: String,
    pub input_monitors: Vec<String>,
    pub pam_dir: Option<String>,
    pub animation: bool,
    pub lock_from: LockFade,
    pub unlock_to: LockFade,
    pub animation_look: LockMotion,
    pub layout: LockLayout,
    /// Write the lock's timing log.
    pub debug: bool,
    pub widgets: LockWidgets,
    pub privacy: BTreeMap<String, LockPrivacy>,
    /// The battery entry's look (absent: `devices`).
    #[serde(default)]
    pub battery: LockBattery,
    /// UPower is on the system bus; false: the battery card shows only the
    /// phone, and the shell never starts its UPower service.
    #[serde(default = "upower_default")]
    pub upower: bool,
    /// `[lock] at_start` as configured: the shell locks at its own first
    /// start from the state cache, before the daemon answers.
    #[serde(default)]
    pub at_start: bool,
    /// `[lock] fingerprint_fresh_ms`: a finger match this soon after the
    /// reader first asks (after a lock or a wake) is ignored.
    #[serde(default = "fresh_default")]
    pub fingerprint_fresh_ms: u32,
}

fn fresh_default() -> u32 {
    1500
}

fn upower_default() -> bool {
    true
}

impl Default for LockInfo {
    fn default() -> Self {
        LockInfo {
            enable: true,
            default: LockView::default(),
            monitors: BTreeMap::new(),
            input: "main".into(),
            input_monitors: Vec::new(),
            pam_dir: None,
            animation: true,
            lock_from: LockFade::Desktop,
            unlock_to: LockFade::Desktop,
            animation_look: LockMotion::Blur,
            layout: LockLayout::Split,
            debug: false,
            widgets: LockWidgets::Cards,
            privacy: lock_privacy_defaults(),
            battery: LockBattery::default(),
            upower: true,
            at_start: false,
            fingerprint_fresh_ms: 1500,
        }
    }
}

crate::part!(LockInfo = "lock");

/// The daemon wants the session locked.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
#[serde(transparent)]
pub struct LockRequest(pub bool);

crate::part!(LockRequest = "lock_request");

/// The lock (asked for or up) shows whole at once, without its lock-in: a
/// sleep is coming, or the session just started.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
#[serde(transparent)]
pub struct LockAtOnce(pub bool);

crate::part!(LockAtOnce = "lock_at_once");

/// `[lock] fingerprint`: whether the lock also asks for a finger.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum FingerprintMode {
    /// On when fprintd has a reader and the user an enrolled finger.
    Auto,
    /// Password only.
    Off,
}

/// Whether the lock runs its fingerprint conversation, as the daemon
/// knows it.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum FingerprintReader {
    /// `fingerprint = "off"`, or no lock module.
    #[default]
    Off,
    /// fprintd has a reader and an enrolled finger for this user.
    Available,
    /// No fprintd, no reader or no enrolled finger.
    Unavailable,
    /// Not known yet, or fprintd could not be asked (a denied or failed
    /// call): the lock tries, and pam_fprintd's own failure stops it.
    Unknown,
}

/// The lock's fingerprint: the reader, whether the lid is closed (a
/// reader in the keyboard deck can't be reached then), and what the reader
/// says while a verify runs.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
pub struct LockFingerprint {
    pub reader: FingerprintReader,
    pub lid_closed: bool,
    /// The screens are off (the shell's idle `screens_off` stage): the
    /// reader keeps running; a no-match then wakes them (`WakeScreens`).
    pub screens_off: bool,
    /// A finger is on the reader (fprintd's `finger-present`).
    pub finger_present: bool,
    /// No-matches seen since the daemon started (`verify-no-match`); the
    /// shell counts its tries by the difference.
    pub no_matches: u32,
    /// The machine is going to sleep (logind's `PrepareForSleep`) until it
    /// is back: the lock stops the reader before fprintd suspends it.
    pub sleeping: bool,
    /// Grows each time fprintd answers with the reader again after a wake,
    /// a restart of fprintd or a lost reader: the shell starts its limits
    /// over (an "unavailable" from the gap is over).
    pub rearm: u32,
}

crate::part!(LockFingerprint = "lock_fingerprint");

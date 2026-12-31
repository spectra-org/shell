//! The port the power loop reads and writes through: UPower and
//! power-profiles-daemon in `crate::dbus`, a fake in the tests.

use spectra_core::model::Charge;
use spectra_core::rt::BoxFuture;
use spectra_core::rt::sync::mpsc::UnboundedSender;

/// UPower's view: the display device (the laptop battery) and the AC line.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Battery {
    /// The display device is a present battery.
    pub present: bool,
    pub percent: f64,
    pub charge: Charge,
    pub on_battery: bool,
    /// Seconds; 0 unknown.
    pub time_to_empty_s: i64,
    pub time_to_full_s: i64,
    /// Watts; 0 unknown.
    pub rate_w: f64,
}

/// power-profiles-daemon's view.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Profiles {
    pub active: String,
    pub list: Vec<String>,
    /// Why performance is degraded ("lap-detected", "high-operating-temperature").
    pub degraded: Option<String>,
}

/// One of UPower's batteries: the laptop's or a wireless peripheral's.
#[derive(Clone, Debug, PartialEq)]
pub struct Device {
    pub kind: DeviceKind,
    /// The model; empty when unknown.
    pub name: String,
    pub percent: f64,
    pub charge: Charge,
    pub time_to_empty_s: i64,
    pub time_to_full_s: i64,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DeviceKind {
    Laptop,
    Mouse,
    Keyboard,
    Headset,
    Gamepad,
}

/// What logind can do to the machine.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Action {
    Suspend,
    Hibernate,
    PowerOff,
    Reboot,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Update {
    /// UPower answered (`Some`) or is gone (`None`).
    Battery(Option<Battery>),
    /// power-profiles-daemon answered or is gone.
    Profiles(Option<Profiles>),
    /// logind's LidClosed (`None`: no logind).
    Lid(Option<bool>),
}

pub trait Backend: Send + Sync + 'static {
    /// Watches until dropped, sending every change (the first reading too).
    fn watch(&self, tx: UnboundedSender<Update>) -> BoxFuture<'static, ()>;
    /// Switches the power profile.
    fn set_profile(&self, profile: String) -> BoxFuture<'static, anyhow::Result<()>>;
    /// Watches UPower's battery devices until dropped, sending the whole
    /// list at the start and after each change.
    fn watch_devices(&self, tx: UnboundedSender<Vec<Device>>) -> BoxFuture<'static, ()>;
    /// Suspends, hibernates, powers off or reboots.
    fn act(&self, action: Action) -> BoxFuture<'static, anyhow::Result<()>>;
}

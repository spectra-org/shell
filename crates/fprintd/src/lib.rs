//! fprintd (`net.reactivated.Fprint`, system bus): the D-Bus proxies, the
//! ten finger names and what fprintd's errors mean. Shared by the lock
//! (read-only: the reader and the enrolled fingers) and the fingerprint
//! window (claim, enroll, delete). No feature lives here.

mod errors;
mod fingers;

pub use errors::{Failure, failure, failure_name};
pub use fingers::{FINGERS, is_finger};

#[cfg(feature = "fake")]
pub mod fake;

/// The bus name; only root may own it on the system bus.
pub const SERVICE: &str = "net.reactivated.Fprint";
/// Where the readers live (`…/Device/0`, …).
pub const DEVICES: &str = "/net/reactivated/Fprint/Device";
/// The reader's interface.
pub const DEVICE: &str = "net.reactivated.Fprint.Device";

#[zbus::proxy(
    interface = "net.reactivated.Fprint.Manager",
    default_service = "net.reactivated.Fprint",
    default_path = "/net/reactivated/Fprint/Manager"
)]
pub trait Manager {
    /// `NoSuchDevice` without a reader.
    fn get_default_device(&self) -> zbus::Result<zbus::OwnedObjectPath>;
}

#[zbus::proxy(
    interface = "net.reactivated.Fprint.Device",
    default_service = "net.reactivated.Fprint"
)]
pub trait Device {
    /// `""`: the caller's own user (no claim needed; `NoEnrolledPrints`
    /// when there are none).
    fn list_enrolled_fingers(&self, username: &str) -> zbus::Result<Vec<String>>;
    /// `""`: the caller. Needs the `verify` or `enroll` polkit action.
    fn claim(&self, username: &str) -> zbus::Result<()>;
    fn release(&self) -> zbus::Result<()>;
    /// One of `FINGERS`. Needs `enroll` (a polkit prompt by default).
    fn enroll_start(&self, finger: &str) -> zbus::Result<()>;
    /// Also after a finished enroll (fprintd wants it).
    fn enroll_stop(&self) -> zbus::Result<()>;
    /// Claimed; needs `enroll`.
    fn delete_enrolled_finger(&self, finger: &str) -> zbus::Result<()>;
    /// Every finger of the claiming user. Claimed; needs `enroll`.
    #[zbus(name = "DeleteEnrolledFingers2")]
    fn delete_enrolled_fingers2(&self) -> zbus::Result<()>;

    /// `(result, done)`: `enroll-stage-passed`, a retry hint, or a final one.
    #[zbus(signal)]
    fn enroll_status(&self, result: &str, done: bool) -> zbus::Result<()>;

    #[zbus(property, name = "name")]
    fn name(&self) -> zbus::Result<String>;
    /// -1 until claimed.
    #[zbus(property, name = "num-enroll-stages")]
    fn num_enroll_stages(&self) -> zbus::Result<i32>;
    /// `press` or `swipe`.
    #[zbus(property, name = "scan-type")]
    fn scan_type(&self) -> zbus::Result<String>;
}

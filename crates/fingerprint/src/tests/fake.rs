//! A fake fprintd on a private bus (a `dbus-daemon` of its own with no
//! service files, so nothing real is ever activated): the Manager and one
//! Device, with the errors and signals a test asks for. Never the system
//! bus. Skipped when no `dbus-daemon` is on PATH (the Nix check sandbox).

use std::io::{BufRead, BufReader};
use std::process::{Child, Command, Stdio};
use std::sync::{Arc, Mutex};

use zbus::OwnedObjectPath;
use zbus::object_server::{InterfaceRef, SignalEmitter};

pub const DEVICE_PATH: &str = "/net/reactivated/Fprint/Device/0";

pub struct PrivateBus {
    child: Child,
    pub address: String,
    _dir: tempfile::TempDir,
}

impl Drop for PrivateBus {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

pub fn private_bus() -> Option<PrivateBus> {
    let dir = tempfile::tempdir().unwrap();
    let conf = dir.path().join("bus.conf");
    let config = format!(
        "<!DOCTYPE busconfig PUBLIC \"-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN\" \
         \"http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd\">\
         <busconfig><type>session</type><listen>unix:dir={}</listen>\
         <auth>EXTERNAL</auth><policy context=\"default\">\
         <allow send_destination=\"*\"/><allow receive_sender=\"*\"/><allow own=\"*\"/></policy></busconfig>",
        dir.path().display()
    );
    std::fs::write(&conf, config).unwrap();
    let mut child = Command::new("dbus-daemon")
        .arg(format!("--config-file={}", conf.display()))
        .args(["--nofork", "--print-address=1"])
        .env_remove("DBUS_SESSION_BUS_ADDRESS")
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .ok()?;
    let mut line = String::new();
    BufReader::new(child.stdout.take()?)
        .read_line(&mut line)
        .ok()?;
    Some(PrivateBus {
        child,
        address: line.trim().to_owned(),
        _dir: dir,
    })
}

#[derive(zbus::DBusError, Debug)]
#[zbus(prefix = "net.reactivated.Fprint.Error")]
pub enum FprintError {
    #[zbus(error)]
    ZBus(zbus::Error),
    NoSuchDevice(String),
    NoEnrolledPrints(String),
    AlreadyInUse(String),
    PermissionDenied(String),
    ClaimDevice(String),
    Internal(String),
}

/// What the fake does and what it saw.
#[derive(Default)]
pub struct Fake {
    pub reader: bool,
    pub enrolled: Vec<String>,
    pub claimed: bool,
    pub enrolling: Option<String>,
    pub stages: i32,
    /// The next Claim fails with this (`AlreadyInUse`, `PermissionDenied`).
    pub claim_error: Option<&'static str>,
    /// The next EnrollStart fails with this.
    pub enroll_error: Option<&'static str>,
    pub calls: Vec<String>,
}

pub type Shared = Arc<Mutex<Fake>>;

fn err(name: &str) -> FprintError {
    let m = String::from("fake");
    match name {
        "AlreadyInUse" => FprintError::AlreadyInUse(m),
        "PermissionDenied" => FprintError::PermissionDenied(m),
        "NoSuchDevice" => FprintError::NoSuchDevice(m),
        _ => FprintError::Internal(m),
    }
}

struct Manager(Shared);

#[zbus::interface(name = "net.reactivated.Fprint.Manager")]
impl Manager {
    fn get_default_device(&self) -> Result<OwnedObjectPath, FprintError> {
        if !self.0.lock().unwrap().reader {
            return Err(FprintError::NoSuchDevice("no reader".into()));
        }
        Ok(OwnedObjectPath::try_from(DEVICE_PATH).unwrap())
    }
}

pub struct Device(Shared);

impl Device {
    fn log(&self, c: &str) -> std::sync::MutexGuard<'_, Fake> {
        let mut f = self.0.lock().unwrap();
        f.calls.push(c.to_string());
        f
    }
}

#[zbus::interface(name = "net.reactivated.Fprint.Device")]
impl Device {
    fn list_enrolled_fingers(&self, username: &str) -> Result<Vec<String>, FprintError> {
        let f = self.log(&format!("list {username}"));
        if f.enrolled.is_empty() {
            return Err(FprintError::NoEnrolledPrints("none".into()));
        }
        Ok(f.enrolled.clone())
    }
    fn claim(&self, username: &str) -> Result<(), FprintError> {
        let mut f = self.log(&format!("claim {username}"));
        if let Some(e) = f.claim_error.take() {
            return Err(err(e));
        }
        if f.claimed {
            return Err(FprintError::AlreadyInUse("claimed".into()));
        }
        f.claimed = true;
        Ok(())
    }
    fn release(&self) -> Result<(), FprintError> {
        let mut f = self.log("release");
        if !f.claimed {
            return Err(FprintError::ClaimDevice("not claimed".into()));
        }
        f.claimed = false;
        f.enrolling = None;
        Ok(())
    }
    fn enroll_start(&self, finger: &str) -> Result<(), FprintError> {
        let mut f = self.log(&format!("enroll {finger}"));
        if !f.claimed {
            return Err(FprintError::ClaimDevice("not claimed".into()));
        }
        if let Some(e) = f.enroll_error.take() {
            return Err(err(e));
        }
        f.enrolling = Some(finger.to_string());
        Ok(())
    }
    fn enroll_stop(&self) -> Result<(), FprintError> {
        let mut f = self.log("stop");
        f.enrolling = None;
        Ok(())
    }
    fn delete_enrolled_finger(&self, finger: &str) -> Result<(), FprintError> {
        let mut f = self.log(&format!("delete {finger}"));
        if !f.claimed {
            return Err(FprintError::ClaimDevice("not claimed".into()));
        }
        f.enrolled.retain(|x| x != finger);
        Ok(())
    }
    #[zbus(name = "DeleteEnrolledFingers2")]
    fn delete_enrolled_fingers2(&self) -> Result<(), FprintError> {
        let mut f = self.log("delete all");
        if !f.claimed {
            return Err(FprintError::ClaimDevice("not claimed".into()));
        }
        f.enrolled.clear();
        Ok(())
    }

    #[zbus(signal)]
    pub async fn enroll_status(
        emitter: &SignalEmitter<'_>,
        result: &str,
        done: bool,
    ) -> zbus::Result<()>;

    #[zbus(property, name = "name")]
    fn name(&self) -> String {
        "Fake Prometheus".into()
    }
    #[zbus(property, name = "num-enroll-stages")]
    fn num_enroll_stages(&self) -> i32 {
        let f = self.0.lock().unwrap();
        if f.claimed { f.stages } else { -1 }
    }
    #[zbus(property, name = "scan-type")]
    fn scan_type(&self) -> String {
        "press".into()
    }
}

/// The fake on `bus`: its state and a handle to send `EnrollStatus`.
pub struct Fprintd {
    pub fake: Shared,
    device: InterfaceRef<Device>,
    _conn: zbus::Connection,
}

impl Fprintd {
    pub async fn start(bus: &PrivateBus, fake: Fake) -> Fprintd {
        let fake = Arc::new(Mutex::new(fake));
        let conn = zbus::connection::Builder::address(bus.address.as_str())
            .name("net.reactivated.Fprint")
            .serve_at("/net/reactivated/Fprint/Manager", Manager(fake.clone()))
            .serve_at(DEVICE_PATH, Device(fake.clone()))
            .build()
            .await
            .unwrap();
        let device = conn
            .object_server()
            .interface::<_, Device>(DEVICE_PATH)
            .await
            .unwrap();
        Fprintd {
            fake,
            device,
            _conn: conn,
        }
    }

    /// The reader says `result` (a scan happened).
    pub async fn status(&self, result: &str, done: bool) {
        Device::enroll_status(self.device.signal_emitter(), result, done)
            .await
            .unwrap();
    }

    pub fn calls(&self) -> Vec<String> {
        self.fake.lock().unwrap().calls.clone()
    }
}

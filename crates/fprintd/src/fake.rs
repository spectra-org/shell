//! A fake fprintd on a private bus (a `dbus-daemon` of its own with no
//! service files, so nothing real is ever activated): the Manager and one
//! Device, with the errors and signals a test asks for; the reader can move
//! to a new path (a resume re-plugs it) and fprintd can restart. Never the system
//! bus. Skipped when no `dbus-daemon` is on PATH (the Nix check sandbox).

use std::io::{BufRead, BufReader};
use std::process::{Child, Command, Stdio};
use std::sync::{Arc, Mutex};

use zbus::OwnedObjectPath;
use zbus::object_server::{InterfaceRef, SignalEmitter};

/// The reader's path after `n` re-plugs.
pub fn device_path(n: u32) -> String {
    format!("/net/reactivated/Fprint/Device/{n}")
}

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
    /// Which `device_path` the reader is at (fprintd numbers each new one).
    pub device: u32,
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
        let n = self.0.lock().unwrap().device;
        Ok(OwnedObjectPath::try_from(device_path(n)).unwrap())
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

    #[zbus(signal)]
    pub async fn verify_status(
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

/// The fake on `bus`: its state and handles to send its signals, re-plug the
/// reader and restart fprintd.
pub struct Fprintd {
    pub fake: Shared,
    address: String,
    conn: Option<zbus::Connection>,
}

impl Fprintd {
    pub async fn start(bus: &PrivateBus, fake: Fake) -> Fprintd {
        let mut f = Fprintd {
            fake: Arc::new(Mutex::new(fake)),
            address: bus.address.clone(),
            conn: None,
        };
        f.up().await;
        f
    }

    async fn up(&mut self) {
        let path = device_path(self.fake.lock().unwrap().device);
        let conn = zbus::connection::Builder::address(self.address.as_str())
            .name("net.reactivated.Fprint")
            .serve_at(
                "/net/reactivated/Fprint/Manager",
                Manager(self.fake.clone()),
            )
            .serve_at(path, Device(self.fake.clone()))
            .build()
            .await
            .unwrap();
        self.conn = Some(conn);
    }

    fn conn(&self) -> &zbus::Connection {
        self.conn.as_ref().expect("fake fprintd is down")
    }

    async fn device(&self) -> InterfaceRef<Device> {
        let path = device_path(self.fake.lock().unwrap().device);
        self.conn()
            .object_server()
            .interface::<_, Device>(path)
            .await
            .unwrap()
    }

    /// The reader says `result` while enrolling (a scan happened).
    pub async fn status(&self, result: &str, done: bool) {
        let d = self.device().await;
        Device::enroll_status(d.signal_emitter(), result, done)
            .await
            .unwrap();
    }

    /// The reader says `result` while verifying.
    pub async fn verify_status(&self, result: &str, done: bool) {
        let d = self.device().await;
        Device::verify_status(d.signal_emitter(), result, done)
            .await
            .unwrap();
    }

    /// The reader goes away (`present` false: unplugged, as on suspend) or
    /// comes back at the next path (fprintd numbers a re-plugged reader
    /// anew); a claim does not survive it.
    pub async fn replug(&self, present: bool) {
        let old = device_path(self.fake.lock().unwrap().device);
        let server = self.conn().object_server();
        let _ = server.remove::<Device, _>(old.as_str()).await;
        let path = {
            let mut f = self.fake.lock().unwrap();
            f.claimed = false;
            f.enrolling = None;
            f.reader = present;
            if !present {
                return;
            }
            f.device += 1;
            device_path(f.device)
        };
        server.at(path, Device(self.fake.clone())).await.unwrap();
    }

    /// fprintd stops (its name leaves the bus) or starts again (the reader
    /// at the next path, no claim).
    pub async fn running(&mut self, up: bool) {
        if let Some(c) = self.conn.take() {
            let _ = c.close().await;
        }
        if up {
            {
                let mut f = self.fake.lock().unwrap();
                f.claimed = false;
                f.enrolling = None;
                f.device += 1;
            }
            self.up().await;
        }
    }

    pub fn calls(&self) -> Vec<String> {
        self.fake.lock().unwrap().calls.clone()
    }
}

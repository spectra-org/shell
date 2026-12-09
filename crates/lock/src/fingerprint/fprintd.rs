//! fprintd adapter (`net.reactivated.Fprint`, system bus): the default
//! reader and this user's enrolled fingers, read-only. Both calls need
//! only the `verify` polkit action, which an active local session has
//! without a prompt. Needs the real system bus, so it has no unit test;
//! the error mapping is tested.

use zbus::OwnedObjectPath;

use super::Probe;

#[zbus::proxy(
    interface = "net.reactivated.Fprint.Manager",
    default_service = "net.reactivated.Fprint",
    default_path = "/net/reactivated/Fprint/Manager"
)]
trait Manager {
    fn get_default_device(&self) -> zbus::Result<OwnedObjectPath>;
}

#[zbus::proxy(
    interface = "net.reactivated.Fprint.Device",
    default_service = "net.reactivated.Fprint"
)]
trait Device {
    /// `""`: the caller's own user.
    fn list_enrolled_fingers(&self, username: &str) -> zbus::Result<Vec<String>>;
}

/// Asks fprintd on the system bus.
pub async fn probe() -> Probe {
    match ask().await {
        Ok(p) => p,
        Err(e) => {
            let p = classify(&e);
            if p == Probe::Failed {
                eprintln!("lock: fprintd: {e}; the lock tries the finger anyway");
            }
            p
        }
    }
}

async fn ask() -> zbus::Result<Probe> {
    let conn = zbus::Connection::system().await?;
    let manager = ManagerProxy::new(&conn).await?;
    let path = manager.get_default_device().await?;
    let device = DeviceProxy::builder(&conn)
        .path(path)
        .cache_properties(zbus::proxy::CacheProperties::No)
        .build()
        .await?;
    let fingers = device.list_enrolled_fingers("").await?;
    Ok(if fingers.is_empty() {
        Probe::NoFinger
    } else {
        Probe::Ready
    })
}

fn classify(e: &zbus::Error) -> Probe {
    match e {
        zbus::Error::MethodError(name, _, _) => classify_name(name.as_str()),
        zbus::Error::FDO(f) => match **f {
            zbus::fdo::Error::ServiceUnknown(_) | zbus::fdo::Error::NameHasNoOwner(_) => {
                Probe::NoReader
            }
            _ => Probe::Failed,
        },
        _ => Probe::Failed,
    }
}

/// A D-Bus error name as fprintd (or the bus) sends it.
pub fn classify_name(name: &str) -> Probe {
    match name {
        "org.freedesktop.DBus.Error.ServiceUnknown"
        | "org.freedesktop.DBus.Error.NameHasNoOwner"
        | "net.reactivated.Fprint.Error.NoSuchDevice" => Probe::NoReader,
        "net.reactivated.Fprint.Error.NoEnrolledPrints" => Probe::NoFinger,
        _ => Probe::Failed,
    }
}

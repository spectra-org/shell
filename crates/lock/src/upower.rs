//! UPower presence: the lock's battery entry needs UPower on the
//! system bus. Desktops often have none; there Quickshell's UPower service
//! logs "Could not start UPower" as soon as the battery card touches it, so
//! the daemon probes the bus once per (re)load and leaves the entry out.
//! The probe needs the real system bus, so it has no unit test; dropping
//! the entry is tested in `tests.rs`.

use crate::Config;

const NAME: &str = "org.freedesktop.UPower";

/// True when UPower runs or can be started on the system bus.
pub async fn present() -> anyhow::Result<bool> {
    let conn = zbus::Connection::system().await?;
    let dbus = zbus::fdo::DBusProxy::new(&conn).await?;
    let name = zbus::names::BusName::try_from(NAME)?;
    if dbus.name_has_owner(name).await? {
        return Ok(true);
    }
    Ok(dbus
        .list_activatable_names()
        .await?
        .iter()
        .any(|n| n.as_str() == NAME))
}

impl Config {
    /// Leaves "battery" out of every view (no UPower).
    pub fn drop_battery(&mut self) {
        self.entries.retain(|e| e != "battery");
        for o in &mut self.monitors {
            if let Some(entries) = &mut o.entries {
                entries.retain(|e| e != "battery");
            }
        }
    }
}

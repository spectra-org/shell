//! UPower presence: the lock's battery card reads UPower on the system
//! bus. Desktops often have none; there Quickshell's UPower service logs
//! "Could not start UPower" as soon as the card touches it, so the daemon
//! probes the bus once per (re)load and tells the shell (`upower`); the card
//! then shows only the phone. The probe needs the real system bus, so it
//! has no unit test; the flag is tested in `tests.rs`.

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

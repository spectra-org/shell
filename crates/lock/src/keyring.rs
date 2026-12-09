//! Whether the login keyring is locked, for the lock's note after a
//! fingerprint unlock (pam_gnome_keyring gets no secret from a finger).
//! Read-only: the default collection's `Locked` on the session bus, never
//! an unlock, never a D-Bus activation (no Secret Service running: unknown).
//! Needs a real session bus, so it has no unit test.

use std::time::Duration;

const DEST: &str = "org.freedesktop.secrets";
const DEFAULT: &str = "/org/freedesktop/secrets/aliases/default";

/// `Some(locked)`, or `None` when there is no Secret Service, no default
/// collection, or no answer within `wait`.
pub async fn locked(wait: Duration) -> Option<bool> {
    spectra_core::rt::time::timeout(wait, ask())
        .await
        .ok()?
        .ok()
}

async fn ask() -> zbus::Result<bool> {
    let conn = zbus::Connection::session().await?;
    let dbus = zbus::fdo::DBusProxy::new(&conn).await?;
    if !dbus
        .name_has_owner(zbus::names::BusName::try_from(DEST)?)
        .await?
    {
        return Err(zbus::Error::Failure("no Secret Service".into()));
    }
    let props = zbus::fdo::PropertiesProxy::builder(&conn)
        .destination(DEST)
        .path(DEFAULT)
        .build()
        .await?;
    let v = props
        .get(
            zbus::names::InterfaceName::try_from("org.freedesktop.Secret.Collection")?,
            "Locked",
        )
        .await?;
    bool::try_from(v)
}

//! The sending process of a `Notify` call: asked of the bus daemon by
//! the caller's unique name. Used only to find the app's window on a click;
//! kept in the loop's memory, never in history.

use zbus::Connection;
use zbus::message::Header;

const DBUS: &str = "org.freedesktop.DBus";

/// The sender's pid, or `None` (peer-to-peer, no sender, or the bus would
/// not tell).
pub async fn pid(conn: &Connection, header: &Header<'_>) -> Option<u32> {
    let sender = header.sender()?;
    let reply = conn
        .call_method(
            Some(DBUS),
            "/org/freedesktop/DBus",
            Some(DBUS),
            "GetConnectionUnixProcessID",
            &(sender.as_str(),),
        )
        .await
        .ok()?;
    reply.body().deserialize::<u32>().ok()
}

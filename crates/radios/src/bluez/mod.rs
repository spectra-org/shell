//! Pairing over BlueZ (system bus; `DBUS_SYSTEM_BUS_ADDRESS` moves it):
//! the agent on its own connection, Pair() from that connection, then
//! Trusted and Connect(). Everything else about Bluetooth (power,
//! discovery, connect, forget) is the shell's, through Quickshell.

pub mod agent;

use std::time::Duration;

use spectra_core::rt::sync::mpsc::UnboundedSender;
use spectra_core::rt::time::timeout;

use crate::port::Update;
use agent::{Agent, Answer, PATH};

const BLUEZ: &str = "org.bluez";
const DEVICE: &str = "org.bluez.Device1";
/// BlueZ gives a pairing about 60 s; a little more so its own error wins.
const PAIR_LIMIT: Duration = Duration::from_secs(75);
const CALL_LIMIT: Duration = Duration::from_secs(10);

async fn proxy<'a>(
    conn: &zbus::Connection,
    path: &'a str,
    iface: &'a str,
) -> anyhow::Result<zbus::Proxy<'a>> {
    Ok(zbus::Proxy::new(conn, BLUEZ, path, iface).await?)
}

async fn limited<T>(
    what: &str,
    d: Duration,
    f: impl Future<Output = zbus::Result<T>>,
) -> anyhow::Result<T> {
    match timeout(d, f).await {
        Ok(r) => Ok(r?),
        Err(_) => anyhow::bail!("{what} timed out"),
    }
}

pub async fn pair(
    device: String,
    tx: UnboundedSender<Update>,
    answer: Answer,
) -> anyhow::Result<()> {
    let conn = zbus::connection::Builder::system()
        .serve_at(PATH, Agent { tx, answer })
        .build()
        .await?;
    let manager = proxy(&conn, "/org/bluez", "org.bluez.AgentManager1").await?;
    let path = zbus::ObjectPath::try_from(PATH)?;
    limited(
        "RegisterAgent",
        CALL_LIMIT,
        manager.call_method("RegisterAgent", &(&path, "KeyboardDisplay")),
    )
    .await?;
    let dev = proxy(&conn, &device, DEVICE).await?;
    let paired = limited("Pair", PAIR_LIMIT, dev.call_method("Pair", &())).await;
    let _ = manager.call_method("UnregisterAgent", &(&path,)).await;
    paired?;
    if let Err(e) = limited("Trusted", CALL_LIMIT, async {
        dev.set_property("Trusted", true)
            .await
            .map_err(zbus::Error::from)
    })
    .await
    {
        eprintln!("radios: trusting the new device failed: {e}");
    }
    if let Err(e) = limited("Connect", PAIR_LIMIT, dev.call_method("Connect", &())).await {
        eprintln!("radios: connecting the new device failed: {e}");
    }
    Ok(())
}

pub async fn cancel(device: String) -> anyhow::Result<()> {
    let conn = zbus::Connection::system().await?;
    let dev = proxy(&conn, &device, DEVICE).await?;
    limited(
        "CancelPairing",
        CALL_LIMIT,
        dev.call_method("CancelPairing", &()),
    )
    .await?;
    Ok(())
}

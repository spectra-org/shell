//! The D-Bus adapter of the port: UPower and power-profiles-daemon on the
//! system bus (`DBUS_SYSTEM_BUS_ADDRESS` moves it, e.g. to a fake in a
//! check). Read-only but for the profile. A missing service leaves its
//! half quiet, a hung bus is given up after a timeout; nothing here fails
//! the daemon. Needs a bus, so the decisions are tested in the loop and
//! this adapter against `examples/fake-power.rs`.

mod devices;
mod logind;
mod ppd;
mod props;
mod upower;

use std::time::Duration;

use spectra_core::rt::BoxFuture;
use spectra_core::rt::sync::mpsc::UnboundedSender;
use spectra_core::rt::time::timeout;

use crate::port::{Action, Backend, Device, Update};

const TIMEOUT: Duration = Duration::from_secs(3);

/// The real system bus.
pub struct System;

async fn connect() -> anyhow::Result<zbus::Connection> {
    match timeout(TIMEOUT, zbus::Connection::system()).await {
        Ok(c) => Ok(c?),
        Err(_) => anyhow::bail!("the system bus timed out"),
    }
}

/// Whether `name` runs or can be started on `conn`.
async fn present(conn: &zbus::Connection, name: &str) -> anyhow::Result<bool> {
    let dbus = zbus::fdo::DBusProxy::new(conn).await?;
    let bus_name = zbus::names::BusName::try_from(name)?;
    if dbus.name_has_owner(bus_name).await? {
        return Ok(true);
    }
    Ok(dbus
        .list_activatable_names()
        .await?
        .iter()
        .any(|n| n.as_str() == name))
}

impl Backend for System {
    fn watch(&self, tx: UnboundedSender<Update>) -> BoxFuture<'static, ()> {
        Box::pin(async move {
            let conn = match connect().await {
                Ok(c) => c,
                Err(e) => {
                    eprintln!("power: no system bus ({e}); no battery or profiles");
                    return;
                }
            };
            let battery = upower::watch(conn.clone(), tx.clone());
            let profiles = ppd::watch(conn.clone(), tx.clone());
            let lid = logind::watch(conn, tx);
            spectra_core::rt::future::zip(spectra_core::rt::future::zip(battery, profiles), lid)
                .await;
        })
    }

    fn set_profile(&self, profile: String) -> BoxFuture<'static, anyhow::Result<()>> {
        Box::pin(async move {
            let conn = connect().await?;
            timeout(TIMEOUT, ppd::set(&conn, &profile))
                .await
                .map_err(|_| anyhow::anyhow!("power-profiles-daemon timed out"))?
        })
    }

    fn watch_devices(&self, tx: UnboundedSender<Vec<Device>>) -> BoxFuture<'static, ()> {
        Box::pin(async move {
            match connect().await {
                Ok(c) => devices::watch(c, tx).await,
                Err(e) => eprintln!("power: no system bus ({e}); no batteries"),
            }
        })
    }

    fn act(&self, action: Action) -> BoxFuture<'static, anyhow::Result<()>> {
        Box::pin(async move {
            let conn = connect().await?;
            timeout(TIMEOUT, logind::act(&conn, action))
                .await
                .map_err(|_| anyhow::anyhow!("logind timed out"))?
        })
    }
}

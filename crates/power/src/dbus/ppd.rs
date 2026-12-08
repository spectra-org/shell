//! power-profiles-daemon: the active profile and the list, under its new
//! name or the old net.hadess one.

use std::collections::HashMap;

use spectra_core::rt::stream::StreamExt;
use spectra_core::rt::sync::mpsc::UnboundedSender;
use zbus::OwnedVariant as OwnedValue;

use super::props::{Object, Props, str_of};
use crate::port::{Profiles, Update};

/// (bus name and interface, path), newest first.
const NAMES: [(&str, &str); 2] = [
    (
        "org.freedesktop.UPower.PowerProfiles",
        "/org/freedesktop/UPower/PowerProfiles",
    ),
    ("net.hadess.PowerProfiles", "/net/hadess/PowerProfiles"),
];

pub fn profiles(p: &Props) -> Profiles {
    let list = p
        .get("Profiles")
        .and_then(|v| Vec::<HashMap<String, OwnedValue>>::try_from(v.try_clone().ok()?).ok())
        .unwrap_or_default()
        .iter()
        .map(|m| str_of(m, "Profile"))
        .filter(|s| !s.is_empty())
        .collect();
    let degraded = str_of(p, "PerformanceDegraded");
    Profiles {
        active: str_of(p, "ActiveProfile"),
        list,
        degraded: (!degraded.is_empty()).then_some(degraded),
    }
}

async fn object(conn: &zbus::Connection) -> anyhow::Result<Option<Object>> {
    for (name, path) in NAMES {
        if super::present(conn, name).await? {
            return Ok(Some(Object::new(conn, name, path, name).await?));
        }
    }
    Ok(None)
}

pub async fn watch(conn: zbus::Connection, tx: UnboundedSender<Update>) {
    if let Err(e) = follow(&conn, &tx).await {
        eprintln!("power: power-profiles-daemon: {e}; no profiles");
        let _ = tx.send(Update::Profiles(None));
    }
}

async fn follow(conn: &zbus::Connection, tx: &UnboundedSender<Update>) -> anyhow::Result<()> {
    let Some(obj) = object(conn).await? else {
        eprintln!("power: no power-profiles-daemon on the system bus; no profiles");
        return Ok(());
    };
    let mut changes = obj.changes().await?;
    loop {
        if tx
            .send(Update::Profiles(Some(profiles(&obj.all().await?))))
            .is_err()
        {
            return Ok(());
        }
        if changes.next().await.is_none() {
            anyhow::bail!("power-profiles-daemon's signals ended");
        }
    }
}

pub async fn set(conn: &zbus::Connection, profile: &str) -> anyhow::Result<()> {
    let obj = object(conn)
        .await?
        .ok_or_else(|| anyhow::anyhow!("no power-profiles-daemon"))?;
    obj.set("ActiveProfile", profile).await
}

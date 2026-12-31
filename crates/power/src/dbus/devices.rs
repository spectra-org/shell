//! UPower's devices: the laptop battery and the wireless peripherals that
//! report a charge. Any signal from UPower reads the list again.

use spectra_core::rt::stream::StreamExt;
use spectra_core::rt::sync::mpsc::UnboundedSender;
use zbus::OwnedObjectPath;
use zbus::{MatchRule, MessageStream};

use super::props::{Object, Props, bool_of, f64_of, i64_of, str_of, u32_of};
use super::upower::charge;
use crate::port::{Device, DeviceKind};

const NAME: &str = "org.freedesktop.UPower";

/// UPower's device type; a battery only counts as the laptop's when it
/// powers the machine.
pub fn kind(t: u32, power_supply: bool) -> Option<DeviceKind> {
    match t {
        2 if power_supply => Some(DeviceKind::Laptop),
        5 => Some(DeviceKind::Mouse),
        6 => Some(DeviceKind::Keyboard),
        12 => Some(DeviceKind::Gamepad),
        17 | 19 => Some(DeviceKind::Headset),
        _ => None,
    }
}

pub fn device(p: &Props) -> Option<Device> {
    Some(Device {
        kind: kind(u32_of(p, "Type"), bool_of(p, "PowerSupply"))?,
        name: str_of(p, "Model"),
        percent: f64_of(p, "Percentage"),
        charge: charge(u32_of(p, "State")),
        time_to_empty_s: i64_of(p, "TimeToEmpty"),
        time_to_full_s: i64_of(p, "TimeToFull"),
    })
}

async fn read(conn: &zbus::Connection) -> anyhow::Result<Vec<Device>> {
    let paths: Vec<OwnedObjectPath> = conn
        .call_method(
            Some(NAME),
            "/org/freedesktop/UPower",
            Some(NAME),
            "EnumerateDevices",
            &(),
        )
        .await?
        .body()
        .deserialize()?;
    let mut out = Vec::new();
    for path in paths {
        let obj = Object::new(conn, NAME, path, "org.freedesktop.UPower.Device").await?;
        // A device may go between the list and the read.
        if let Ok(p) = obj.all().await {
            out.extend(device(&p));
        }
    }
    Ok(out)
}

pub async fn watch(conn: zbus::Connection, tx: UnboundedSender<Vec<Device>>) {
    if let Err(e) = follow(&conn, &tx).await {
        eprintln!("power: UPower's devices: {e}; no batteries");
        let _ = tx.send(Vec::new());
    }
}

async fn follow(conn: &zbus::Connection, tx: &UnboundedSender<Vec<Device>>) -> anyhow::Result<()> {
    if !super::present(conn, NAME).await? {
        return Ok(());
    }
    let rule = MatchRule::builder()
        .msg_type(zbus::message::Type::Signal)
        .sender(NAME)
        .build()?;
    // Subscribed before the first read, so no change is missed.
    let mut signals = MessageStream::for_match_rule(rule, conn, None).await?;
    loop {
        if tx.send(read(conn).await?).is_err() {
            return Ok(());
        }
        if signals.next().await.is_none() {
            anyhow::bail!("UPower's signals ended");
        }
    }
}

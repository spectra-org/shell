//! UPower: the display device (the laptop battery) and OnBattery.

use spectra_core::model::Charge;
use spectra_core::rt::stream::StreamExt;
use spectra_core::rt::sync::mpsc::UnboundedSender;

use super::props::{Object, Props, bool_of, f64_of, i64_of, u32_of};
use crate::port::{Battery, Update};

const NAME: &str = "org.freedesktop.UPower";
const DEVICE: &str = "/org/freedesktop/UPower/devices/DisplayDevice";
/// UPower's device type of a battery.
const TYPE_BATTERY: u32 = 2;

/// UPower's device state number.
pub fn charge(state: u32) -> Charge {
    match state {
        1 => Charge::Charging,
        2 | 3 | 6 => Charge::Discharging,
        4 => Charge::Full,
        5 => Charge::Pending,
        _ => Charge::Unknown,
    }
}

pub fn battery(dev: &Props, on_battery: bool) -> Battery {
    Battery {
        present: u32_of(dev, "Type") == TYPE_BATTERY && bool_of(dev, "IsPresent"),
        percent: f64_of(dev, "Percentage"),
        charge: charge(u32_of(dev, "State")),
        on_battery,
        time_to_empty_s: i64_of(dev, "TimeToEmpty"),
        time_to_full_s: i64_of(dev, "TimeToFull"),
        rate_w: f64_of(dev, "EnergyRate"),
    }
}

async fn read(root: &Object, dev: &Object) -> anyhow::Result<Battery> {
    let on = bool_of(&root.all().await?, "OnBattery");
    Ok(battery(&dev.all().await?, on))
}

pub async fn watch(conn: zbus::Connection, tx: UnboundedSender<Update>) {
    if let Err(e) = follow(&conn, &tx).await {
        eprintln!("power: UPower: {e}; no battery");
        let _ = tx.send(Update::Battery(None));
    }
}

async fn follow(conn: &zbus::Connection, tx: &UnboundedSender<Update>) -> anyhow::Result<()> {
    if !super::present(conn, NAME).await? {
        eprintln!("power: no UPower on the system bus; no battery");
        return Ok(());
    }
    let root = Object::new(conn, NAME, "/org/freedesktop/UPower", NAME).await?;
    let dev = Object::new(conn, NAME, DEVICE, "org.freedesktop.UPower.Device").await?;
    let mut changes = root.changes().await?.or(dev.changes().await?);
    loop {
        if tx
            .send(Update::Battery(Some(read(&root, &dev).await?)))
            .is_err()
        {
            return Ok(());
        }
        if changes.next().await.is_none() {
            anyhow::bail!("UPower's signals ended");
        }
    }
}

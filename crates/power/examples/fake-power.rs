//! A fake UPower and power-profiles-daemon for checks: serves the display
//! device, OnBattery and the profiles on the bus in DBUS_SYSTEM_BUS_ADDRESS
//! (refuses to run without it: never on the real system bus).
//!
//! fake-power [--percent N] [--charging|--full] [--drain] [--no-profiles]
//!   --drain: one percent less every 2 s (the warnings, the bar's colours).

use std::collections::HashMap;
use std::time::Duration;

use zbus::OwnedVariant;
use zbus::object_server::SignalEmitter;

struct UPower {
    on_battery: bool,
}

#[zbus::interface(name = "org.freedesktop.UPower")]
impl UPower {
    #[zbus(property)]
    fn on_battery(&self) -> bool {
        self.on_battery
    }
}

struct Device {
    percent: f64,
    state: u32,
}

#[zbus::interface(name = "org.freedesktop.UPower.Device")]
impl Device {
    #[zbus(property, name = "Type")]
    fn kind(&self) -> u32 {
        2
    }
    #[zbus(property)]
    fn is_present(&self) -> bool {
        true
    }
    #[zbus(property)]
    fn percentage(&self) -> f64 {
        self.percent
    }
    #[zbus(property)]
    fn state(&self) -> u32 {
        self.state
    }
    #[zbus(property)]
    fn time_to_empty(&self) -> i64 {
        if self.state == 2 {
            (self.percent * 144.0) as i64
        } else {
            0
        }
    }
    #[zbus(property)]
    fn time_to_full(&self) -> i64 {
        if self.state == 1 {
            ((100.0 - self.percent) * 60.0) as i64
        } else {
            0
        }
    }
    #[zbus(property)]
    fn energy_rate(&self) -> f64 {
        if self.state == 4 { 0.0 } else { 9.4 }
    }
}

struct PowerProfiles {
    active: String,
}

#[zbus::interface(name = "org.freedesktop.UPower.PowerProfiles")]
impl PowerProfiles {
    #[zbus(property)]
    fn active_profile(&self) -> String {
        self.active.clone()
    }
    #[zbus(property)]
    fn set_active_profile(&mut self, p: String) {
        eprintln!("fake-power: profile {p}");
        self.active = p;
    }
    #[zbus(property)]
    fn profiles(&self) -> Vec<HashMap<String, OwnedVariant>> {
        ["power-saver", "balanced", "performance"]
            .iter()
            .map(|p| {
                let v = OwnedVariant::try_from(zbus::Variant::from(*p)).expect("a string");
                HashMap::from([("Profile".to_string(), v)])
            })
            .collect()
    }
    #[zbus(property)]
    fn performance_degraded(&self) -> String {
        String::new()
    }
}

const DEVICE: &str = "/org/freedesktop/UPower/devices/DisplayDevice";

fn main() -> anyhow::Result<()> {
    if std::env::var_os("DBUS_SYSTEM_BUS_ADDRESS").is_none() {
        anyhow::bail!("set DBUS_SYSTEM_BUS_ADDRESS to a private bus; never the real system bus");
    }
    let args: Vec<String> = std::env::args().skip(1).collect();
    let has = |f: &str| args.iter().any(|a| a == f);
    let percent: f64 = args
        .iter()
        .position(|a| a == "--percent")
        .and_then(|i| args.get(i + 1)?.parse().ok())
        .unwrap_or(80.0);
    let state = if has("--charging") {
        1
    } else if has("--full") {
        4
    } else {
        2
    };
    spectra_core::rt::block_on(async move {
        let mut b = zbus::connection::Builder::system()
            .name("org.freedesktop.UPower")
            .serve_at(
                "/org/freedesktop/UPower",
                UPower {
                    on_battery: state == 2,
                },
            )
            .serve_at(DEVICE, Device { percent, state });
        if !has("--no-profiles") {
            b = b.name("org.freedesktop.UPower.PowerProfiles").serve_at(
                "/org/freedesktop/UPower/PowerProfiles",
                PowerProfiles {
                    active: "balanced".into(),
                },
            );
        }
        let conn = b.build().await?;
        eprintln!("fake-power: serving at {percent} %, state {state}");
        let dev = conn.object_server().interface::<_, Device>(DEVICE).await?;
        loop {
            spectra_core::rt::time::sleep(Duration::from_secs(2)).await;
            if !has("--drain") {
                continue;
            }
            let mut d = dev.get_mut().await;
            d.percent = (d.percent - 1.0).max(0.0);
            let e: &SignalEmitter<'_> = dev.signal_emitter();
            d.percentage_changed(e).await?;
            d.time_to_empty_changed(e).await?;
        }
    })
}

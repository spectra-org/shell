//! A fake UPower and power-profiles-daemon for checks: serves the display
//! device, a laptop battery and a mouse, OnBattery and the profiles on the
//! bus in DBUS_SYSTEM_BUS_ADDRESS (refuses to run without it: never on the
//! real system bus). logind is fake-radios' (crates/radios/examples).
//!
//! fake-power [--percent N] [--charging|--full] [--drain] [--no-battery]
//!            [--no-profiles] [--control FILE]
//!   --drain: one percent less every 2 s (the warnings, the bar's colours).
//!   --control: a check writes "<percent> <UPower state>" there (1 charging,
//!     2 discharging, 4 full); read every half second.

use std::collections::HashMap;
use std::time::Duration;

use zbus::object_server::SignalEmitter;
use zbus::{OwnedObjectPath, OwnedVariant};

struct UPower {
    on_battery: bool,
    devices: Vec<&'static str>,
}

#[zbus::interface(name = "org.freedesktop.UPower")]
impl UPower {
    #[zbus(property)]
    fn on_battery(&self) -> bool {
        self.on_battery
    }
    fn enumerate_devices(&self) -> Vec<OwnedObjectPath> {
        self.devices
            .iter()
            .map(|p| OwnedObjectPath::try_from(*p).expect("a path"))
            .collect()
    }
}

struct Device {
    /// UPower's type: 2 battery, 5 mouse.
    kind: u32,
    model: &'static str,
    percent: f64,
    state: u32,
}

#[zbus::interface(name = "org.freedesktop.UPower.Device")]
impl Device {
    #[zbus(property, name = "Type")]
    fn kind(&self) -> u32 {
        self.kind
    }
    #[zbus(property)]
    fn power_supply(&self) -> bool {
        self.kind == 2
    }
    #[zbus(property)]
    fn model(&self) -> String {
        self.model.into()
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

const DISPLAY: &str = "/org/freedesktop/UPower/devices/DisplayDevice";
const BATTERY: &str = "/org/freedesktop/UPower/devices/battery_BAT0";
const MOUSE: &str = "/org/freedesktop/UPower/devices/mouse_hidpp_0";

async fn set(conn: &zbus::Connection, percent: f64, state: u32) -> zbus::Result<()> {
    for path in [DISPLAY, BATTERY] {
        // Without --no-battery both are served.
        let Ok(dev) = conn.object_server().interface::<_, Device>(path).await else {
            continue;
        };
        let mut d = dev.get_mut().await;
        if d.percent == percent && d.state == state {
            continue;
        }
        d.percent = percent;
        d.state = state;
        let e: &SignalEmitter<'_> = dev.signal_emitter();
        d.percentage_changed(e).await?;
        d.state_changed(e).await?;
        d.time_to_empty_changed(e).await?;
        d.time_to_full_changed(e).await?;
    }
    let root = conn
        .object_server()
        .interface::<_, UPower>("/org/freedesktop/UPower")
        .await?;
    let mut u = root.get_mut().await;
    if u.on_battery != (state == 2) {
        u.on_battery = state == 2;
        u.on_battery_changed(root.signal_emitter()).await?;
    }
    Ok(())
}

fn main() -> anyhow::Result<()> {
    if std::env::var_os("DBUS_SYSTEM_BUS_ADDRESS").is_none() {
        anyhow::bail!("set DBUS_SYSTEM_BUS_ADDRESS to a private bus; never the real system bus");
    }
    let args: Vec<String> = std::env::args().skip(1).collect();
    let has = |f: &str| args.iter().any(|a| a == f);
    let value = |f: &str| {
        args.iter()
            .position(|a| a == f)
            .and_then(|i| args.get(i + 1).cloned())
    };
    let percent: f64 = value("--percent")
        .and_then(|v| v.parse().ok())
        .unwrap_or(80.0);
    let control = value("--control");
    let state = if has("--charging") {
        1
    } else if has("--full") {
        4
    } else {
        2
    };
    let battery = !has("--no-battery");
    spectra_core::rt::block_on(async move {
        let mut devices = Vec::new();
        if battery {
            devices.push(BATTERY);
        }
        devices.push(MOUSE);
        let dev = |kind, model, percent, state| Device {
            kind,
            model,
            percent,
            state,
        };
        let mut b = zbus::connection::Builder::system()
            .name("org.freedesktop.UPower")
            .serve_at(
                "/org/freedesktop/UPower",
                UPower {
                    on_battery: battery && state == 2,
                    devices,
                },
            )
            .serve_at(MOUSE, dev(5, "MX Master", 72.0, 2));
        if battery {
            b = b
                .serve_at(DISPLAY, dev(2, "", percent, state))
                .serve_at(BATTERY, dev(2, "Test battery", percent, state));
        } else {
            // UPower's display device without a battery.
            b = b.serve_at(DISPLAY, dev(0, "", 0.0, 0));
        }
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
        let (mut percent, mut ticks) = (percent, 0u32);
        loop {
            spectra_core::rt::time::sleep(Duration::from_millis(500)).await;
            ticks += 1;
            if let Some(file) = &control {
                let text = std::fs::read_to_string(file).unwrap_or_default();
                let mut words = text.split_whitespace();
                if let (Some(p), Some(s)) = (words.next(), words.next())
                    && let (Ok(p), Ok(s)) = (p.parse(), s.parse())
                {
                    set(&conn, p, s).await?;
                }
            } else if has("--drain") && ticks.is_multiple_of(4) {
                percent = (percent - 1.0).max(0.0);
                set(&conn, percent, state).await?;
            }
        }
    })
}

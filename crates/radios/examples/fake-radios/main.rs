//! Fake NetworkManager, BlueZ and logind for checks, on the bus in
//! DBUS_SYSTEM_BUS_ADDRESS (refuses to run without it: never on the real
//! system bus). Enough for Quickshell's Networking and Bluetooth, the
//! daemon's pairing agent, the lid and the backlight.
//!
//! fake-radios [--no-wifi] [--no-bluetooth] [--lid-closed] [--flip-lid SECS]
//!   NetworkManager: one Wi-Fi card, Home-5G (saved, connected), Café
//!     Guest (open), Neighbour-5G (secured); WirelessEnabled writable.
//!   BlueZ: hci0, WH-1000 Headphones (paired, connected, 72 %), K380
//!     Keyboard (new; Pair() asks the caller's agent to confirm 482915),
//!     Car Kit (new; Pair() asks the agent for a PIN, 0000 pairs it; Flip
//!     Speaker comes in reach 2 s after it asks).
//!   logind: LidClosed (flipped every SECS with --flip-lid), the session
//!     `auto` logs SetBrightness.

mod bluez;
mod logind;
mod nm;

use std::sync::Arc;
use std::sync::atomic::AtomicBool;
use std::time::Duration;

use zbus::OwnedObjectPath;

use bluez::*;
use logind::*;
use nm::*;

fn path(p: &str) -> OwnedObjectPath {
    OwnedObjectPath::try_from(p).expect("a path")
}

fn main() -> anyhow::Result<()> {
    if std::env::var_os("DBUS_SYSTEM_BUS_ADDRESS").is_none() {
        anyhow::bail!("set DBUS_SYSTEM_BUS_ADDRESS to a private bus; never the real system bus");
    }
    let args: Vec<String> = std::env::args().skip(1).collect();
    let has = |f: &str| args.iter().any(|a| a == f);
    let flip: Option<u64> = args
        .iter()
        .position(|a| a == "--flip-lid")
        .and_then(|i| args.get(i + 1)?.parse().ok());
    spectra_core::rt::block_on(async move {
        let mut b = zbus::connection::Builder::system()
            .name("org.freedesktop.login1")
            .serve_at(
                "/org/freedesktop/login1",
                Login {
                    lid: has("--lid-closed"),
                },
            )
            .serve_at("/org/freedesktop/login1/session/auto", Session);
        if !has("--no-wifi") {
            b = b
                .name("org.freedesktop.NetworkManager")
                .serve_at(NM, Manager { wifi: true })
                .serve_at(NM_DEV, Device)
                .serve_at(NM_DEV, Wireless)
                .serve_at(NM_SAVED, Saved)
                .serve_at(NM_ACTIVE, Active);
            for i in 0..APS.len() {
                b = b.serve_at(ap_path(i), Ap(i));
            }
        }
        if !has("--no-bluetooth") {
            let agent: AgentSlot = Arc::default();
            let dev = |name, address, icon, on, asks| BtDevice {
                name,
                address,
                asks,
                icon,
                paired: AtomicBool::new(on),
                connected: AtomicBool::new(on),
                agent: agent.clone(),
            };
            b = b
                .name("org.bluez")
                .serve_at("/", zbus::fdo::ObjectManager)
                .serve_at("/org/bluez", AgentManager(agent.clone()))
                .serve_at(
                    HCI,
                    Adapter {
                        powered: true,
                        discovering: false,
                    },
                )
                .serve_at(
                    PHONES,
                    dev(
                        "WH-1000 Headphones",
                        "02:00:00:00:00:0A",
                        "audio-headphones",
                        true,
                        Asks::Confirm(482915),
                    ),
                )
                .serve_at(PHONES, Battery(72))
                .serve_at(
                    KEYBOARD,
                    dev(
                        "K380 Keyboard",
                        "02:00:00:00:00:0B",
                        "input-keyboard",
                        false,
                        Asks::Confirm(482915),
                    ),
                )
                .serve_at(
                    CARKIT,
                    dev(
                        "Car Kit",
                        "02:00:00:00:00:0C",
                        "audio-card",
                        false,
                        Asks::Pin,
                    ),
                );
        }
        let conn = b.build().await?;
        eprintln!("fake-radios: serving");
        let login = conn
            .object_server()
            .interface::<_, Login>("/org/freedesktop/login1")
            .await?;
        loop {
            spectra_core::rt::time::sleep(Duration::from_secs(flip.unwrap_or(3600))).await;
            if flip.is_none() {
                continue;
            }
            let mut l = login.get_mut().await;
            l.lid = !l.lid;
            eprintln!("fake-radios: lid {}", if l.lid { "closed" } else { "open" });
            l.lid_closed_changed(login.signal_emitter()).await?;
        }
    })
}

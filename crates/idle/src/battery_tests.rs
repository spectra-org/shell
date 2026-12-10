//! `[idle.battery]`: the timeouts on battery, the dim and suspend stages.

use super::tests::{out, report, start};
use super::*;
use spectra_core::model::{Charge, PowerInfo};

fn power(on_battery: bool) -> Event {
    Event::slice(PowerInfo {
        present: true,
        upower: true,
        on_battery,
        charge: if on_battery {
            Charge::Discharging
        } else {
            Charge::Charging
        },
        ..Default::default()
    })
}

const BATTERY: &str = "mode = \"timer\"\nlock_after_min = 10\n[battery]\ndim_after = 120\nlock_after = 180\nsuspend_after = 600\n";

async fn info(rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>) -> IdleInfo {
    loop {
        let e = tests::next(rx).await.expect("an idle info");
        if let Some(i) = e.part::<IdleInfo>() {
            return i.clone();
        }
    }
}

#[test]
fn battery_values_fall_back_to_ac() {
    let c = tests::cfg(
        "mode = \"timer\"\nlock_after_min = 10\nscreens_off_after_min = 15\n[battery]\nlock_after = 180\n",
    );
    let ac = c.info(false);
    assert_eq!(
        (
            ac.dim_after_s,
            ac.lock_after_s,
            ac.screens_off_after_s,
            ac.suspend_after_s
        ),
        (0, 600, 900, 0)
    );
    let b = c.info(true);
    assert_eq!(
        (
            b.dim_after_s,
            b.lock_after_s,
            b.screens_off_after_s,
            b.suspend_after_s
        ),
        (0, 180, 900, 0)
    );
    assert!(b.on_battery && !ac.on_battery);
}

#[test]
fn battery_validate_rejects() {
    let c = tests::cfg("[battery]\ndim_after = 90000\n");
    assert!(
        c.validate()
            .unwrap_err()
            .to_string()
            .contains("battery.dim_after")
    );
    let c = tests::cfg("[battery]\ndim_percent = 101\n");
    assert!(
        c.validate()
            .unwrap_err()
            .to_string()
            .contains("dim_percent")
    );
}

#[spectra_core::rt::test]
async fn on_battery_publishes_the_battery_timeouts() {
    let (bus, mut rx) = start(BATTERY);
    assert_eq!(info(&mut rx).await.lock_after_s, 600);
    bus.publish(power(true));
    let i = info(&mut rx).await;
    assert!(i.on_battery);
    assert_eq!(
        (i.dim_after_s, i.lock_after_s, i.suspend_after_s),
        (120, 180, 600)
    );
    bus.publish(power(false));
    assert_eq!(info(&mut rx).await.lock_after_s, 600);
}

#[spectra_core::rt::test]
async fn dim_lowers_the_backlight_and_input_brings_it_back() {
    let (bus, mut rx) = start(BATTERY);
    info(&mut rx).await;
    bus.publish(power(true));
    info(&mut rx).await;
    report(&bus, IdleStage::Dim, true);
    assert_eq!(out(&mut rx).await, Some(Event::Dim(Some(30))));
    assert!(info(&mut rx).await.dimmed);
    report(&bus, IdleStage::Dim, false);
    assert_eq!(out(&mut rx).await, Some(Event::Dim(None)));
    assert!(!info(&mut rx).await.dimmed);
}

#[spectra_core::rt::test]
async fn plugging_in_while_dimmed_undims() {
    let (bus, mut rx) = start(BATTERY);
    bus.publish(power(true));
    report(&bus, IdleStage::Dim, true);
    assert_eq!(out(&mut rx).await, Some(Event::Dim(Some(30))));
    bus.publish(power(false));
    assert_eq!(out(&mut rx).await, Some(Event::Dim(None)));
}

#[spectra_core::rt::test]
async fn dim_is_held_like_the_other_stages() {
    let (bus, mut rx) = start(&BATTERY.replace("timer", "context"));
    bus.publish(power(true));
    bus.publish(tests::hold(true));
    report(&bus, IdleStage::Dim, true);
    assert_eq!(out(&mut rx).await, None);
}

#[spectra_core::rt::test]
async fn suspend_asks_the_launcher_once_per_idle() {
    let (bus, mut rx) = start(BATTERY);
    bus.publish(power(true));
    report(&bus, IdleStage::Suspend, true);
    match out(&mut rx).await {
        Some(Event::Action { kind, params, .. }) => {
            assert_eq!(kind, "launcher.power");
            assert_eq!(params, serde_json::json!("suspend"));
        }
        e => panic!("{e:?}"),
    }
    report(&bus, IdleStage::Suspend, true);
    assert_eq!(out(&mut rx).await, None);
}

#[spectra_core::rt::test]
async fn no_suspend_on_ac() {
    let (bus, mut rx) = start(BATTERY);
    bus.publish(power(false));
    report(&bus, IdleStage::Suspend, true);
    report(&bus, IdleStage::Dim, true);
    assert_eq!(out(&mut rx).await, None);
}

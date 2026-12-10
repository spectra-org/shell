use serde_json::{Value, json};
use spectra_core::reactions::Registry;

use super::*;

fn info(percent: u8, on_battery: bool, profile: &str) -> PowerInfo {
    PowerInfo {
        present: true,
        upower: true,
        percent,
        on_battery,
        profile: profile.into(),
        ..Default::default()
    }
}

fn change(before: PowerInfo, now: PowerInfo) -> Event {
    Event::PowerChanged {
        before: Some(Box::new(before)),
        now: Box::new(now),
    }
}

fn trigger(r: &Registry, kind: &str, params: Value, e: &Event) -> Option<Value> {
    let (_, m) = r.triggers.iter().find(|(k, _)| k.kind == kind).unwrap();
    m(&params, e)
}

fn cond(r: &Registry, kind: &str, params: Value, e: &Event) -> Option<bool> {
    let (_, o) = r.conditions.iter().find(|(k, _)| k.kind == kind).unwrap();
    o(&params, e)
}

#[test]
fn battery_trigger_fires_on_crossing_only() {
    let r = crate::kinds::registry();
    let below = json!({ "below": 5 });
    let fire = |a, b| {
        trigger(
            &r,
            "power.battery",
            below.clone(),
            &change(info(a, true, ""), info(b, true, "")),
        )
    };
    assert_eq!(fire(5, 4), Some(json!({ "percent": 4 })));
    assert_eq!(fire(4, 3), None);
    assert_eq!(fire(6, 5), None);
    let first = Event::PowerChanged {
        before: None,
        now: Box::new(info(3, true, "")),
    };
    assert_eq!(trigger(&r, "power.battery", below, &first), None);
    let up = change(info(80, false, ""), info(81, false, ""));
    assert!(trigger(&r, "power.battery", json!({ "above": 80 }), &up).is_some());
}

#[test]
fn source_and_profile_triggers() {
    let r = crate::kinds::registry();
    let unplug = change(info(50, false, "balanced"), info(50, true, "balanced"));
    assert!(trigger(&r, "power.source", json!("battery"), &unplug).is_some());
    assert!(trigger(&r, "power.source", json!("ac"), &unplug).is_none());
    let saver = change(info(50, true, "balanced"), info(50, true, "power-saver"));
    assert!(trigger(&r, "power.profile", json!("power-saver"), &saver).is_some());
    assert!(trigger(&r, "power.profile", json!(["performance"]), &saver).is_none());
    // The first profile reading is not a switch.
    let first = change(info(50, true, ""), info(50, true, "balanced"));
    assert!(trigger(&r, "power.profile", json!("balanced"), &first).is_none());
}

#[test]
fn conditions_read_the_state() {
    let r = crate::kinds::registry();
    let s = Event::slice(info(4, true, "balanced"));
    assert_eq!(
        cond(&r, "power.battery", json!({ "below": 5 }), &s),
        Some(true)
    );
    assert_eq!(
        cond(&r, "power.battery", json!({ "below": 20, "above": 4 }), &s),
        Some(false)
    );
    assert_eq!(cond(&r, "power.source", json!("battery"), &s), Some(true));
    assert_eq!(cond(&r, "power.source", json!("ac"), &s), Some(false));
    assert_eq!(cond(&r, "power.profile", json!("balanced"), &s), Some(true));
    // No battery: no level holds; a desktop runs on ac.
    let desk = Event::slice(PowerInfo::default());
    assert_eq!(
        cond(&r, "power.battery", json!({ "above": 0 }), &desk),
        Some(false)
    );
    assert_eq!(cond(&r, "power.source", json!("ac"), &desk), Some(true));
    assert_eq!(
        cond(&r, "power.source", json!("ac"), &Event::LockRequest),
        None
    );
}

#[test]
fn params_are_checked() {
    let r = crate::kinds::registry();
    let check = |kind: &str, v: Value| {
        let (k, _) = r.conditions.iter().find(|(k, _)| k.kind == kind).unwrap();
        (k.check)(&v)
    };
    assert!(check("power.battery", json!({ "below": 5 })).is_ok());
    assert!(check("power.battery", json!({ "under": 5 })).is_err());
    assert!(check("power.source", json!("mains")).is_err());
    let a = r
        .actions
        .iter()
        .find(|k| k.kind == "power.profile")
        .unwrap();
    assert!((a.check)(&json!("power-saver")).is_ok());
    assert!((a.check)(&json!(3)).is_err());
}

#[test]
fn battery_mode_triggers_on_a_switch_and_holds() {
    let r = crate::kinds::registry();
    let mode = |on| PowerInfo {
        battery_mode: on,
        ..info(50, on, "")
    };
    let e = change(mode(false), mode(true));
    assert!(trigger(&r, "power.battery_mode", json!(true), &e).is_some());
    assert!(trigger(&r, "power.battery_mode", json!(false), &e).is_none());
    let same = change(mode(true), mode(true));
    assert!(trigger(&r, "power.battery_mode", json!(true), &same).is_none());
    let s = Event::slice(mode(true));
    assert_eq!(cond(&r, "power.battery_mode", json!(true), &s), Some(true));
    assert_eq!(
        cond(&r, "power.battery_mode", json!(false), &s),
        Some(false)
    );
}

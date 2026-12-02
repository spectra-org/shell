use std::sync::{Arc, Mutex};
use std::time::Duration;

use serde_json::json;

use super::*;
use crate::testkit::compiled;

const DAY: &str = "[modes.day]\npriority = 5\nactive_while = { time = \"06:00-18:00\" }\n\
    set = { \"wallpaper.group\" = { random = [\"a\", \"b\", \"c\"], every = \"45m\" } }";

type Clock = Arc<Mutex<Local>>;

/// The engine at Mon 09:00 with dice that always take the first choice.
fn engine(toml: &str) -> (Engine, Clock) {
    let c = compiled(toml);
    assert_eq!(c.warnings, Vec::<String>::new());
    let clock: Clock = Arc::new(Mutex::new(Local::at(Weekday::Mon, 9 * 60)));
    let k = clock.clone();
    let e = Engine::new(c, Box::new(move || *k.lock().unwrap())).with_rng(Box::new(|_| 0));
    (e, clock)
}

fn group(out: &[Out]) -> Option<Value> {
    out.iter().find_map(|o| match o {
        Out::Publish(Event::Settings { feature, values }) if feature == "wallpaper" => {
            values.get("group").cloned()
        }
        _ => None,
    })
}

fn saved(out: &[Out]) -> Option<&Value> {
    out.iter().find_map(|o| match o {
        Out::SaveRolls(v) => Some(v),
        _ => None,
    })
}

fn later(clock: &Clock, minutes: u16) {
    let mut l = clock.lock().unwrap();
    *l = Local::at(l.weekday, l.minutes + minutes);
}

#[test]
fn rolls_on_start_and_again_every_period_never_the_same_twice() {
    let (mut e, clock) = engine(DAY);
    let t = Instant::now();
    let out = e.start(t);
    assert_eq!(group(&out), Some(json!("a")));
    assert_eq!(
        saved(&out).unwrap()["rolls"]["day/wallpaper.group"]["value"],
        "a"
    );
    let roll = t + Duration::from_secs(45 * 60);
    assert!(e.next_deadline().unwrap() <= roll);
    assert_eq!(group(&e.on_tick(t + Duration::from_secs(60))), None);
    later(&clock, 45);
    assert_eq!(group(&e.on_tick(roll)), Some(json!("b")), "not a again");
    later(&clock, 45);
    let out = e.on_tick(roll + Duration::from_secs(45 * 60));
    assert_eq!(group(&out), Some(json!("a")), "not b again");
    let x = e.explain();
    let pick = &x["modes"]
        .as_array()
        .unwrap()
        .iter()
        .find(|m| m["name"] == "day")
        .unwrap()["set"][0]["pick"];
    assert_eq!(
        *pick,
        json!({"value": "a", "rolled": "10:30", "next": "11:15"})
    );
}

#[test]
fn a_restart_keeps_a_fresh_pick() {
    let (e, clock) = engine(DAY);
    let epoch = clock.lock().unwrap().epoch;
    let file: RollFile = serde_json::from_value(json!({
        "version": 1,
        "rolls": { "day/wallpaper.group": { "value": "c", "at": epoch - 600 } }
    }))
    .unwrap();
    let mut e = e.with_saved_rolls(file);
    let t = Instant::now();
    let out = e.start(t);
    assert_eq!(group(&out), Some(json!("c")));
    assert_eq!(saved(&out), None, "nothing new to save");
    assert!(e.next_deadline().unwrap() <= t + Duration::from_secs(35 * 60));
    later(&clock, 35);
    let out = e.on_tick(t + Duration::from_secs(35 * 60));
    assert_eq!(group(&out), Some(json!("a")));
}

#[test]
fn a_stale_pick_is_rolled_again_but_not_repeated() {
    let (e, clock) = engine(DAY);
    let epoch = clock.lock().unwrap().epoch;
    let file: RollFile = serde_json::from_value(json!({
        "version": 1,
        "rolls": { "day/wallpaper.group": { "value": "a", "at": epoch - 3600 } }
    }))
    .unwrap();
    let mut e = e.with_saved_rolls(file);
    assert_eq!(group(&e.start(Instant::now())), Some(json!("b")));
}

/// Outranked, the timer waits; winning again rolls at once if it came due.
#[test]
fn an_outranked_pick_waits() {
    let (mut e, clock) = engine(&format!(
        "{DAY}\n[modes.meeting]\npriority = 50\nset = {{ \"wallpaper.group\" = \"fog\" }}"
    ));
    let t = Instant::now();
    assert_eq!(group(&e.start(t)), Some(json!("a")));
    let meeting = Event::Client(spectra_core::protocol::ClientMsg::Mode {
        mode: Mode::parse("meeting").unwrap(),
        setting: Manual::On,
    });
    assert_eq!(group(&e.on_event(&meeting, t)), Some(json!("fog")));
    later(&clock, 50);
    let t2 = t + Duration::from_secs(50 * 60);
    assert_eq!(group(&e.on_tick(t2)), None, "still fog");
    assert!(
        e.next_deadline().is_none_or(|d| d > t2),
        "no deadline left in the past"
    );
    let off = Event::Client(spectra_core::protocol::ClientMsg::Mode {
        mode: Mode::parse("meeting").unwrap(),
        setting: Manual::Off,
    });
    assert_eq!(
        group(&e.on_event(&off, t2)),
        Some(json!("b")),
        "rolled anew"
    );
}

#[test]
fn random_choices_are_checked_against_the_setting() {
    let c = compiled(
        "[modes.day]\nset = { \"wallpaper.group\" = { random = [\"a\", 2] }, \"idle.hold\" = { random = [true], every = \"5s\" } }",
    );
    assert_eq!(c.warnings.len(), 2, "{:?}", c.warnings);
    assert!(c.warnings[0].contains("every"), "{}", c.warnings[0]);
    assert!(
        c.warnings[1].contains("random choice 2"),
        "{}",
        c.warnings[1]
    );
}

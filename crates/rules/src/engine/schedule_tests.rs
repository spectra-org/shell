use std::sync::{Arc, Mutex};
use std::time::Duration;

use super::*;
use crate::testkit::compiled;

type Clock = Arc<Mutex<Local>>;

fn engine(toml: &str, at: Local) -> (Engine, Clock) {
    let c = compiled(toml);
    assert_eq!(c.warnings, Vec::<String>::new());
    let clock: Clock = Arc::new(Mutex::new(at));
    let k = clock.clone();
    (Engine::new(c, Box::new(move || *k.lock().unwrap())), clock)
}

fn on(e: &Engine, name: &str) -> bool {
    e.active().iter().any(|m| m.name() == name)
}

fn set(clock: &Clock, l: Local) {
    *clock.lock().unwrap() = l;
}

#[test]
fn the_short_form_switches_on_the_minute() {
    let mut l = Local::at(Weekday::Mon, 10 * 60 + 30);
    l.seconds = 15;
    let (mut e, clock) = engine(
        "[modes.morning]\nactive_while = { time = \"06:00-11:00\" }",
        l,
    );
    let t = Instant::now();
    e.start(t);
    assert!(on(&e, "morning"));
    // The boundary at 11:00 is 29 min 45 s away; the poll stays as a net.
    assert_eq!(e.boundary, Some(t + Duration::from_secs(29 * 60 + 45)));
    assert_eq!(e.next_deadline(), Some(t + Duration::from_secs(20)));
    set(&clock, Local::at(Weekday::Mon, 11 * 60));
    e.on_tick(t + Duration::from_secs(29 * 60 + 45));
    assert!(!on(&e, "morning"));
    // Next: 06:00 tomorrow is past midnight; the boundary is midnight.
    assert_eq!(
        e.boundary,
        Some(t + Duration::from_secs(29 * 60 + 45 + 13 * 3600))
    );
}

/// A `days` beside a window across midnight is the day it started (136;
/// before, it ended at midnight).
#[test]
fn days_count_from_the_window_start() {
    let toml =
        "[modes.late]\nactive_while = { all = [{ time = \"22:00-02:00\" }, { days = [\"fri\"] }] }";
    for (day, minutes, want) in [
        (Weekday::Fri, 23 * 60, true),
        (Weekday::Sat, 60, true),
        (Weekday::Sat, 23 * 60, false),
        (Weekday::Fri, 60, false),
        (Weekday::Sat, 2 * 60, false),
    ] {
        let (mut e, _) = engine(toml, Local::at(day, minutes));
        e.start(Instant::now());
        assert_eq!(on(&e, "late"), want, "{day:?} {minutes}");
    }
}

#[test]
fn sun_times_come_from_the_location() {
    let toml = "[reactions]\nlocation = \"48.21,16.37\"\n[modes.evening]\nactive_while = { time = \"sunset-06:00\" }";
    let mut l = Local::at(Weekday::Mon, 17 * 60);
    l.offset_min = 60;
    let (mut e, clock) = engine(toml, l);
    let t = Instant::now();
    e.start(t);
    assert!(
        on(&e, "evening"),
        "after sunset (about 16:10 in late November)"
    );
    l.minutes = 15 * 60;
    set(&clock, l);
    e.on_tick(t + Duration::from_secs(20));
    assert!(!on(&e, "evening"));
    let x = e.explain();
    let w = x["modes"]
        .as_array()
        .unwrap()
        .iter()
        .find(|m| m["name"] == "evening")
        .unwrap()["while"]
        .as_str()
        .unwrap()
        .to_string();
    assert!(w.starts_with("time sunset (16:"), "{w}");
}

#[test]
fn sun_times_without_a_location_are_a_config_error() {
    let c = compiled("[modes.evening]\nactive_while = { time = \"sunset-06:00\" }");
    assert_eq!(c.warnings.len(), 1, "{:?}", c.warnings);
    assert!(c.warnings[0].contains("[reactions] location"));
    assert!(c.modes.iter().all(|m| m.mode.name() != "evening"));
    let c = compiled("[reactions]\nlocation = \"north\"");
    assert!(c.warnings[0].contains("lat,lon"), "{:?}", c.warnings);
}

/// Slots of one priority that never overlap are no conflict; ones that
/// do still get the note.
#[test]
fn slots_that_never_overlap_are_no_conflict() {
    let slots = "[reactions]\nlocation = \"48.21,16.37\"\n\
        [modes.morning]\npriority = 5\nactive_while = { time = \"06:00-11:00\" }\nset = { \"wallpaper.group\" = \"calm\" }\n\
        [modes.day]\npriority = 5\nactive_while = { time = \"11:00-sunset\" }\nset = { \"wallpaper.group\" = \"forest\" }\n\
        [modes.evening]\npriority = 5\nactive_while = { time = \"sunset-06:00\" }\nset = { \"wallpaper.group\" = \"night\" }\n";
    assert_eq!(compiled(slots).notes, Vec::<String>::new());
    let c = compiled(&format!(
        "{slots}[modes.late]\npriority = 5\nactive_while = {{ time = \"10:00-12:00\" }}\nset = {{ \"wallpaper.group\" = \"x\" }}"
    ));
    assert_eq!(c.notes.len(), 2, "{:?}", c.notes);
}

#[test]
fn explain_shows_the_next_change() {
    let toml = "[modes.morning]\nactive_while = { time = \"06:00-11:00\" }\n\
                [modes.midweek]\nactive_while = { days = [\"wed\"] }";
    let (mut e, _) = engine(toml, Local::at(Weekday::Mon, 9 * 60));
    e.start(Instant::now());
    let x = e.explain();
    let next = |name: &str| {
        x["modes"]
            .as_array()
            .unwrap()
            .iter()
            .find(|m| m["name"] == name)
            .unwrap()["next"]
            .clone()
    };
    assert_eq!(
        next("morning"),
        serde_json::json!({"at": "11:00", "day": null, "on": false})
    );
    assert_eq!(
        next("midweek"),
        serde_json::json!({"at": "00:00", "day": "wed", "on": true})
    );
    assert_eq!(next("gaming"), Value::Null, "not on the clock");
    assert_eq!(
        x["next_change"],
        serde_json::json!({"at": "11:00", "day": null, "on": false, "mode": "morning"})
    );
}

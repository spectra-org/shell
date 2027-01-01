//! The brightness node's level@1: a level per monitor and the keyboard's,
//! their commands, and `show` when a value changes.

use std::time::{Duration, Instant};

use serde_json::json;
use spectra_contracts::brightness::{Keyboard, Screen, State};
use spectra_contracts::level::Tone;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{BrightnessChange, BrightnessMap, KbdBacklight};
use spectra_router::{In, Manifest, Out, Registry, Router, Setup};

use super::node::next;
use crate::node::level::{Changes, command, levels};

fn state(monitors: &[(&str, u8)], level: u32, max: u32) -> State {
    State {
        monitors: monitors
            .iter()
            .map(|&(name, percent)| Screen {
                name: name.into(),
                percent,
            })
            .collect(),
        keyboard: Keyboard { level, max },
    }
}

#[test]
fn a_level_per_monitor_and_the_keyboards() {
    let l = levels(&state(&[("DP-1", 70)], 0, 2)).levels;
    assert_eq!(l.len(), 2);
    assert_eq!(l[0].id, "brightness:DP-1");
    assert_eq!(l[0].icon, "light_mode");
    assert_eq!(l[0].value, Some(0.7));
    assert_eq!(l[0].monitor.as_deref(), Some("DP-1"));
    assert_eq!((l[0].label.as_str(), l[0].tone), ("", Tone::Secondary));
    assert_eq!((l[0].off, l[0].toggles, l[0].steps), (false, false, None));
    assert_eq!(l[1].id, "keyboard");
    assert_eq!(
        (l[1].label.as_str(), l[1].tone),
        ("Keyboard", Tone::Tertiary)
    );
    assert_eq!(
        (l[1].value, l[1].off, l[1].steps),
        (Some(0.0), true, Some(2))
    );
    assert!(levels(&state(&[], 0, 0)).levels.is_empty());
}

#[test]
fn show_for_a_changed_value_not_for_a_new_one() {
    let t = Instant::now();
    let later = t + Duration::from_secs(5);
    let mut c = Changes::default();
    assert!(c.check(&state(&[("DP-1", 70)], 1, 2), t).is_empty());
    // Quiet for a second after a monitor appears.
    let soon = t + Duration::from_millis(500);
    assert!(c.check(&state(&[("DP-1", 60)], 1, 2), soon).is_empty());
    assert_eq!(
        c.check(&state(&[("DP-1", 65), ("eDP-1", 40)], 1, 2), later),
        ["brightness:DP-1"]
    );
    assert_eq!(
        c.check(&state(&[("DP-1", 65), ("eDP-1", 40)], 2, 2), later),
        ["keyboard"]
    );
    // A keyboard backlight that only just appeared.
    let mut c = Changes::default();
    c.check(&state(&[], 0, 0), t);
    assert!(c.check(&state(&[], 1, 2), later).is_empty());
}

#[test]
fn commands_become_the_modules_events() {
    let s = state(&[("eDP-1", 50)], 1, 2);
    let ok = |name: &str, args| command(&s, name, args).unwrap();
    assert_eq!(
        ok("set", json!({"id": "brightness:eDP-1", "value": 0.3})),
        Event::BrightnessSet {
            monitor: Some("eDP-1".into()),
            change: BrightnessChange::Value(30)
        }
    );
    assert_eq!(
        ok("step", json!({"id": "brightness:eDP-1", "dir": -1})),
        Event::BrightnessSet {
            monitor: Some("eDP-1".into()),
            change: BrightnessChange::Step(-1)
        }
    );
    assert_eq!(
        ok("set", json!({"id": "keyboard", "value": 1.0})),
        Event::KbdBrightnessSet(BrightnessChange::Value(2))
    );
    assert_eq!(
        ok("step", json!({"id": "keyboard", "dir": 1})),
        Event::KbdBrightnessSet(BrightnessChange::Step(1))
    );
    let err = |name: &str, args| command(&s, name, args).unwrap_err();
    assert_eq!(
        err("toggle", json!({"id": "keyboard"})),
        "keyboard cannot be muted"
    );
    assert_eq!(
        err("set", json!({"id": "brightness:DP-9", "value": 1.0})),
        "no controllable monitor DP-9"
    );
    assert_eq!(
        err("step", json!({"id": "nope", "dir": 1})),
        "no level nope"
    );
}

#[spectra_core::rt::test]
async fn passes_the_level_suite_and_says_show() {
    let bus = Bus::new();
    let factory = crate::node::factory(bus.clone());
    let map: BrightnessMap = [("eDP-1".to_string(), 50)].into();
    bus.publish(Event::slice(map));
    bus.publish(Event::slice(KbdBacklight { level: 1, max: 2 }));
    spectra_contracts_test::suite::check(&spectra_contracts::get("level@1"), factory.clone())
        .await
        .unwrap();

    let manifest = |t: &str| Manifest::parse(t, std::path::Path::new("/t")).unwrap();
    let nodes = [
        manifest("name = \"brightness\"\nprovides = [\"level@1\"]\nprocess = \"daemon\""),
        manifest("name = \"ui\"\nneeds = [\"level@1\"]\nprocess = \"qs\"\nalways = true"),
    ];
    let (router, hub) = Router::start(Setup {
        specs: spectra_contracts::specs(),
        registry: Registry {
            nodes: nodes.into_iter().map(|m| (m.name.clone(), m)).collect(),
            errors: vec![],
        },
        factories: [("brightness".to_string(), factory)].into(),
        config: json!({}),
    });
    spectra_core::rt::spawn(hub);
    let c = router.connect();
    c.send(In::Register { node: "ui".into() });
    c.send(In::Subscribe {
        node: Some("ui".into()),
        contract: spectra_contracts::get("level@1").spec.id,
    });
    while !matches!(next(&c).await, Out::Snapshot { .. }) {}
    spectra_core::rt::time::sleep(Duration::from_millis(1100)).await;
    bus.publish(Event::slice(KbdBacklight { level: 2, max: 2 }));
    let mut patched = false;
    loop {
        match next(&c).await {
            Out::Patch { .. } => patched = true,
            Out::Event { name, data, .. } => {
                assert!(patched, "the state comes first");
                assert_eq!((name.as_str(), data), ("show", json!({"id": "keyboard"})));
                return;
            }
            _ => {}
        }
    }
}

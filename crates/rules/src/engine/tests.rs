use std::sync::{Arc, Mutex};
use std::time::Duration;

use serde_json::json;
use spectra_core::model::Game;

use super::*;
use crate::compile::{Source, compile};
use crate::testkit::{registry, source};

type Clock = Arc<Mutex<Local>>;

fn engine(toml: &str) -> (Engine, Clock) {
    let (r, m, ru) = source(toml);
    let c = compile(
        Source {
            reactions: &r,
            modes: &m,
            rules: &ru,
            share: &Default::default(),
            user: &[],
        },
        registry(),
    );
    assert_eq!(c.warnings, Vec::<String>::new());
    let clock: Clock = Arc::new(Mutex::new(Local::at(Weekday::Mon, 9 * 60)));
    let k = clock.clone();
    (Engine::new(c, Box::new(move || *k.lock().unwrap())), clock)
}

fn game(on: bool) -> Event {
    Event::GameChanged(on.then(|| Game {
        class: "steam_app_1".into(),
        monitor: "DP-1".into(),
    }))
}

fn modes(out: &[Out]) -> Option<Vec<&str>> {
    out.iter().find_map(|o| match o {
        Out::Publish(Event::ModesChanged(m)) => Some(m.iter().map(|m| m.name()).collect()),
        _ => None,
    })
}

fn setting(out: &[Out], feature: &str, key: &str) -> Option<Value> {
    out.iter().find_map(|o| match o {
        Out::Publish(Event::Settings { feature: f, values }) if f == feature => {
            values.get(key).cloned()
        }
        _ => None,
    })
}

fn fired(out: &[Out]) -> Vec<String> {
    out.iter()
        .filter_map(|o| match o {
            Out::Fire(f) => Some(f.rule.clone()),
            _ => None,
        })
        .collect()
}

fn mode(name: &str) -> Mode {
    Mode::parse(name).unwrap()
}

#[test]
fn the_gaming_preset_holds_its_settings() {
    let (mut e, _) = engine("");
    let t = Instant::now();
    let first = e.start(t);
    assert_eq!(setting(&first, "stats", "panel"), Some(json!(false)));
    assert_eq!(setting(&first, "idle", "hold"), Some(json!(false)));
    assert_eq!(modes(&first), None, "nothing on: no ModesChanged");
    let on = e.on_event(&game(true), t);
    assert_eq!(modes(&on), Some(vec!["gaming"]));
    assert_eq!(setting(&on, "stats", "panel"), Some(json!(true)));
    assert_eq!(setting(&on, "idle", "hold"), Some(json!(true)));
    // `explain` lists what each mode sets, and what is in force.
    let x = e.explain();
    let gaming = &x["modes"][0];
    let panel = gaming["set"]
        .as_array()
        .unwrap()
        .iter()
        .find(|s| s["key"] == "stats.panel")
        .unwrap();
    assert_eq!(panel["in_force"], true);
    assert_eq!(panel["source"], "preset gaming");
    let hold = &gaming["set"].as_array().unwrap()[0];
    assert_eq!(
        (&hold["key"], &hold["source"]),
        (&json!("idle.hold"), &json!("config: idle.except_modes"))
    );
    assert_eq!(x["modes"][1]["set"][0]["in_force"], false, "sharing is off");
    assert!(
        e.on_event(&game(true), t).is_empty(),
        "no change, nothing out"
    );
    let off = e.on_event(&game(false), t);
    assert_eq!(modes(&off), Some(vec![]));
    assert_eq!(setting(&off, "stats", "panel"), Some(json!(false)));
}

#[test]
fn hysteresis_waits_and_a_flip_back_cancels() {
    let (mut e, _) = engine("[modes.gaming]\nstart_after_ms = 1000\nstop_after_ms = 500");
    let t = Instant::now();
    e.start(t);
    assert_eq!(modes(&e.on_event(&game(true), t)), None);
    assert_eq!(e.next_deadline(), Some(t + Duration::from_secs(1)));
    e.on_event(&game(false), t + Duration::from_millis(400));
    assert_eq!(e.next_deadline(), None, "cancelled");
    e.on_event(&game(true), t + Duration::from_millis(500));
    let on = e.on_tick(t + Duration::from_millis(1500));
    assert_eq!(modes(&on), Some(vec!["gaming"]));
    e.on_event(&game(false), t + Duration::from_secs(2));
    assert_eq!(modes(&e.on_tick(t + Duration::from_millis(2400))), None);
    assert_eq!(
        modes(&e.on_tick(t + Duration::from_millis(2500))),
        Some(vec![])
    );
}

#[test]
fn by_hand_beats_the_condition_and_locked_refuses() {
    let (mut e, _) = engine("[modes.meeting]\n");
    let t = Instant::now();
    e.start(t);
    let hand = |m: &str, s| {
        Event::Client(ClientMsg::Mode {
            mode: mode(m),
            setting: s,
        })
    };
    assert_eq!(
        modes(&e.on_event(&hand("meeting", Manual::On), t)),
        Some(vec!["meeting"])
    );
    assert!(e.on_event(&hand("locked", Manual::On), t).is_empty());
    assert!(e.on_event(&hand("nope", Manual::On), t).is_empty());
    assert_eq!(
        modes(&e.on_event(&hand("meeting", Manual::Auto), t)),
        Some(vec![])
    );
}

#[test]
fn priority_resolves_settings_and_ties_go_to_the_later_mode() {
    let (mut e, _) = engine(
        r#"
[modes.a]
priority = 50
set = { "stats.panel" = false }
[modes.b]
priority = 50
set = { "stats.panel" = true, "idle.hold" = false }
"#,
    );
    let t = Instant::now();
    e.start(t);
    let on = |m: &str| Internal::ModeSet {
        mode: mode(m),
        to: Manual::On,
        cause: vec![],
    };
    e.on_event(&game(true), t);
    let r = e.on_internal(on("a"), t);
    assert_eq!(
        setting(&r, "stats", "panel"),
        Some(json!(false)),
        "50 beats gaming's 10"
    );
    let r = e.on_internal(on("b"), t);
    assert_eq!(
        setting(&r, "stats", "panel"),
        Some(json!(true)),
        "b defined later"
    );
    assert_eq!(setting(&r, "idle", "hold"), Some(json!(false)));
    let (v, by) = &e.resolved()["idle.hold"];
    assert_eq!((v, by), (&json!(false), &Some(mode("b"))));
}

#[test]
fn rules_fire_on_mode_changes_with_their_conditions() {
    let (mut e, _) = engine(
        r#"
[modes.meeting]
on_start = [{ notify = { title = "in" } }]
[[rules]]
name = "light"
on = { "mode.start" = "meeting" }
when = [{ not = { mode = "gaming" } }]
then = [{ "media.pause" = { restore = true } }]
[[rules]]
name = "hello"
on = "daemon.start"
then = [{ delay = 1 }]
"#,
    );
    let t = Instant::now();
    assert_eq!(fired(&e.start(t)), ["hello"]);
    let set = |to| Internal::ModeSet {
        mode: mode("meeting"),
        to,
        cause: vec![],
    };
    let out = e.on_internal(set(Manual::On), t);
    assert_eq!(fired(&out), ["modes.meeting.on_start", "light"]);
    e.on_internal(set(Manual::Off), t);
    e.on_event(&game(true), t);
    assert_eq!(
        fired(&e.on_internal(set(Manual::On), t)),
        ["modes.meeting.on_start"]
    );
}

#[test]
fn a_rule_never_fires_on_its_own_chain_and_deep_chains_stop() {
    let (mut e, _) = engine(
        r#"
[modes.x]
[modes.y]
[[rules]]
name = "a"
on = "mode.start"
then = [{ "mode.on" = "y" }]
"#,
    );
    let t = Instant::now();
    e.start(t);
    let out = e.on_internal(
        Internal::ModeSet {
            mode: mode("x"),
            to: Manual::On,
            cause: vec![],
        },
        t,
    );
    let Some(Out::Fire(f)) = out.iter().find(|o| matches!(o, Out::Fire(_))) else {
        panic!("{out:?}")
    };
    assert_eq!(f.cause, ["a"]);
    let out = e.on_internal(
        Internal::ModeSet {
            mode: mode("y"),
            to: Manual::On,
            cause: f.cause.clone(),
        },
        t,
    );
    assert_eq!(modes(&out), Some(vec!["x", "y"]));
    assert!(fired(&out).is_empty(), "a is in the chain");
    let deep: Vec<String> = ["p", "q", "r", "s"].map(String::from).to_vec();
    assert!(
        e.trigger_core("mode.start", Some(&mode("x")), &deep, t)
            .is_empty()
    );
}

#[test]
fn rate_pause_debounce_and_cooldown() {
    let (mut e, _) = engine(
        r#"
[[rules]]
name = "busy"
on = "lock.start"
then = [{ "media.pause" = {} }]
[[rules]]
name = "calm"
on = "lock.start"
then = [{ "media.pause" = {} }]
debounce_ms = 500
[[rules]]
name = "rare"
on = "lock.start"
then = [{ "media.pause" = {} }]
cooldown_ms = 60000
"#,
    );
    let t = Instant::now();
    e.start(t);
    let lock = Event::LockChanged(true);
    let mut busy = 0;
    let mut rare = 0;
    let mut notices = 0;
    for i in 0..25 {
        let out = e.on_event(&lock, t + Duration::from_millis(i * 100));
        busy += fired(&out).iter().filter(|r| *r == "busy").count();
        rare += fired(&out).iter().filter(|r| *r == "rare").count();
        notices += out
            .iter()
            .filter(|o| matches!(o, Out::Publish(Event::Notice { .. })))
            .count();
    }
    assert_eq!((busy, rare, notices), (20, 1, 1));
    assert_eq!(e.next_deadline(), Some(t + Duration::from_millis(2900)));
    assert!(fired(&e.on_tick(t + Duration::from_millis(2800))).is_empty());
    assert_eq!(fired(&e.on_tick(t + Duration::from_millis(2900))), ["calm"]);
}

#[test]
fn a_failure_is_a_notice_at_most_every_ten_minutes() {
    let (mut e, _) = engine(
        "[[rules]]\nname = \"r\"\non = \"daemon.start\"\nthen = [{ run = { program = \"x\" } }]",
    );
    let t = Instant::now();
    e.start(t);
    let fail = || Internal::Failed {
        rule: "r".into(),
        error: "x: not found".into(),
    };
    assert_eq!(e.on_internal(fail(), t).len(), 1);
    assert!(
        e.on_internal(fail(), t + Duration::from_secs(60))
            .is_empty()
    );
    assert_eq!(e.on_internal(fail(), t + Duration::from_secs(601)).len(), 1);
    let h: Vec<_> = e.history().collect();
    assert_eq!(h[0].error.as_deref(), Some("x: not found"));
}

/// A name known only at runtime (a picture, a mode): skipped with a notice
/// and shown in `explain` (127, you).
#[test]
fn soft_names_fail_at_runtime_not_at_load() {
    let (mut e, _) = engine(
        "[[rules]]\nname = \"r\"\non = \"daemon.start\"\nthen = [{ \"mode.on\" = \"later\" }]",
    );
    let t = Instant::now();
    let Some(Out::Fire(f)) = e.start(t).into_iter().find(|o| matches!(o, Out::Fire(_))) else {
        panic!()
    };
    let out = e.on_internal(
        Internal::ModeSet {
            mode: mode("later"),
            to: Manual::On,
            cause: f.cause,
        },
        t,
    );
    assert!(
        matches!(&out[..], [Out::Publish(Event::Notice { .. })]),
        "{out:?}"
    );
    let x = e.explain();
    assert_eq!(x["firings"][0]["error"], "mode later is not defined");
    let feature = Event::ActionFailed {
        rule: "r".into(),
        error: "wallpaper.set: /w/x.jpg does not exist (yet)".into(),
    };
    e.on_event(&feature, t + Duration::from_secs(700));
    assert_eq!(
        e.explain()["firings"][0]["error"],
        "wallpaper.set: /w/x.jpg does not exist (yet)"
    );
}

#[test]
fn time_conditions_follow_the_clock() {
    let (mut e, clock) = engine(
        r#"
[modes.work]
active_while = { all = [{ time = { from = "08:00", to = "17:00" } }, { days = ["mon", "tue"] }] }
"#,
    );
    let t = Instant::now();
    assert_eq!(modes(&e.start(t)), Some(vec!["work"]));
    clock.lock().unwrap().minutes = 17 * 60;
    let tick = e.next_deadline().unwrap();
    assert_eq!(modes(&e.on_tick(tick)), Some(vec![]));
}

/// `explain` says what turns each mode on, each part with its truth now.
#[test]
fn explain_shows_each_condition_part_now() {
    let (mut e, _) = engine(
        "[modes.work]\nactive_while = { all = [{ not = { mode = \"gaming\" } }, { time = { from = \"08:00\", to = \"17:00\" } }, { days = [\"mon\"] }] }",
    );
    let t = Instant::now();
    e.start(t);
    e.on_event(&Event::ShareHold(true), t);
    let x = e.explain();
    let of = |name: &str| {
        x["modes"]
            .as_array()
            .unwrap()
            .iter()
            .find(|m| m["name"] == name)
            .unwrap()["while"]
            .clone()
    };
    assert_eq!(of("gaming"), "game.active = false");
    assert_eq!(
        of("privacy"),
        "any(sharing.held = true, mode sharing = false)"
    );
    assert_eq!(
        of("work"),
        "all(not(mode gaming = false), time 08:00-17:00 = true, days mon = true)"
    );
}

/// (name, on, setting, switchable, reason).
type Row = (String, bool, Manual, bool, String);

fn states(out: &[Out]) -> Option<Vec<Row>> {
    out.iter().find_map(|o| match o {
        Out::Publish(Event::ModeStatesChanged(s)) => Some(
            s.iter()
                .map(|s| {
                    let name = s.mode.name().to_string();
                    (name, s.on, s.setting, s.switchable, s.reason.clone())
                })
                .collect(),
        ),
        _ => None,
    })
}

fn state_of(out: &[Out], name: &str) -> (bool, Manual, bool, String) {
    let s = states(out).expect("a ModeStatesChanged");
    let (_, on, setting, switchable, reason) = s.into_iter().find(|s| s.0 == name).unwrap();
    (on, setting, switchable, reason)
}

#[test]
fn mode_states_say_who_holds_each_mode() {
    use Manual::{Auto, Off, On};
    let (mut e, _) = engine("[modes.meeting]\n");
    let t = Instant::now();
    let first = e.start(t);
    let names: Vec<String> = states(&first).unwrap().into_iter().map(|s| s.0).collect();
    assert_eq!(
        names,
        ["gaming", "sharing", "locked", "meeting"],
        "no hidden"
    );
    assert_eq!(state_of(&first, "gaming"), (false, Auto, true, "".into()));
    assert_eq!(state_of(&first, "locked"), (false, Auto, false, "".into()));
    let on = e.on_event(&game(true), t);
    let holds = "its condition holds".to_string();
    assert_eq!(state_of(&on, "gaming"), (true, Auto, true, holds));
    let hand = |s| {
        Event::Client(ClientMsg::Mode {
            mode: mode("gaming"),
            setting: s,
        })
    };
    // Forced on while already on: nothing flips, the state still changes.
    let forced = e.on_event(&hand(On), t);
    assert_eq!(modes(&forced), None);
    let by_hand = "set by hand".to_string();
    assert_eq!(
        state_of(&forced, "gaming"),
        (true, On, true, by_hand.clone())
    );
    let off = e.on_event(&hand(Off), t);
    assert_eq!(state_of(&off, "gaming"), (false, Off, true, by_hand));
    assert!(states(&e.on_event(&hand(Off), t)).is_none(), "no change");
}

#[test]
fn a_rule_forcing_a_mode_is_named_as_the_reason() {
    let (mut e, _) = engine("[modes.meeting]\n");
    let t = Instant::now();
    e.start(t);
    let out = e.on_internal(
        Internal::ModeSet {
            mode: mode("meeting"),
            to: Manual::On,
            cause: vec!["call".into()],
        },
        t,
    );
    let (on, _, _, reason) = state_of(&out, "meeting");
    assert_eq!((on, reason.as_str()), (true, "set by rule call"));
}

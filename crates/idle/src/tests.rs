use super::*;
use spectra_core::feature::Feature;
use spectra_core::rt::sync::broadcast::Receiver;
use std::time::Duration;

pub(super) fn cfg(t: &str) -> Config {
    toml::from_str(t).unwrap()
}

pub(super) fn start(c: &str) -> (Bus, Receiver<Event>) {
    let bus = Bus::new();
    let rx = bus.subscribe();
    spectra_core::rt::spawn(run(bus.clone(), cfg(c)));
    (bus, rx)
}

pub(super) async fn next(rx: &mut Receiver<Event>) -> Option<Event> {
    spectra_core::rt::time::timeout(Duration::from_millis(200), rx.recv())
        .await
        .ok()?
        .ok()
}

/// Next event that is not an echo of what the test published itself.
pub(super) async fn out(rx: &mut Receiver<Event>) -> Option<Event> {
    loop {
        match next(rx).await? {
            Event::Client(ClientMsg::Idle { .. })
            | Event::ModesChanged(_)
            | Event::Settings { .. }
            | Event::Slice(_) => {}
            e => return Some(e),
        }
    }
}

pub(super) fn report(bus: &Bus, stage: IdleStage, idle: bool) {
    bus.publish(Event::Client(ClientMsg::Idle { stage, idle }));
}

/// The hold setting, as an except mode holds it.
pub(super) fn hold(on: bool) -> Event {
    Event::Settings {
        feature: "idle".into(),
        values: [("hold".to_string(), on.into())].into(),
    }
}

#[test]
fn allowed_by_mode() {
    assert!(!allowed(&cfg("mode = \"off\""), false));
    let timer = cfg("mode = \"timer\"");
    assert!(allowed(&timer, true));
    let ctx = cfg("mode = \"context\"");
    assert!(!allowed(&ctx, true));
    assert!(allowed(&ctx, false));
}

#[test]
fn except_modes_become_the_hold_setting() {
    let r = IdleFeature(cfg("except_modes = [\"sharing\", \"meeting\"]")).reactions();
    let sets: Vec<_> = r.mode_sets.iter().map(|s| (s.mode.name(), s.key)).collect();
    assert_eq!(sets, [("sharing", "idle.hold"), ("meeting", "idle.hold")]);
    assert_eq!(r.mode_sets[0].source, "config: idle.except_modes");
    assert_eq!(r.settings[0].key, "idle.hold");
}

#[test]
fn validate_rejects() {
    let e = cfg("lock_after_min = 1441").validate().unwrap_err();
    assert!(e.to_string().starts_with("idle: lock_after_min"), "{e}");
    let e = cfg("screens_off_after_min = 1441").validate().unwrap_err();
    assert!(
        e.to_string().starts_with("idle: screens_off_after_min"),
        "{e}"
    );
    assert!(toml::from_str::<Config>("mode = \"x\"").is_err());
    assert!(toml::from_str::<Config>("nope = 1").is_err());
    cfg("").validate().unwrap();
}

#[spectra_core::rt::test]
async fn info_published() {
    let (_bus, mut rx) = start("mode = \"context\"");
    assert_eq!(
        next(&mut rx).await,
        Some(Event::slice(IdleInfo {
            enable: true,
            lock_after_s: 600,
            screens_off_after_s: 900,
            respect_inhibitors: true,
            ..Default::default()
        }))
    );
}

#[spectra_core::rt::test]
async fn lock_fires_once_per_idle() {
    let (bus, mut rx) = start("mode = \"timer\"");
    report(&bus, IdleStage::Lock, true);
    report(&bus, IdleStage::Lock, true);
    assert_eq!(out(&mut rx).await, Some(Event::LockRequest));
    assert_eq!(out(&mut rx).await, None);
    report(&bus, IdleStage::Lock, false);
    report(&bus, IdleStage::Lock, true);
    assert_eq!(out(&mut rx).await, Some(Event::LockRequest));
    assert_eq!(out(&mut rx).await, None);
}

#[spectra_core::rt::test]
async fn exception_blocks_then_fires_at_once() {
    let (bus, mut rx) = start("mode = \"context\"");
    bus.publish(hold(true));
    report(&bus, IdleStage::Lock, true);
    assert_eq!(out(&mut rx).await, None);
    bus.publish(hold(false));
    assert_eq!(out(&mut rx).await, Some(Event::LockRequest));
}

#[spectra_core::rt::test]
async fn no_lock_when_already_locked() {
    let (bus, mut rx) = start("mode = \"timer\"");
    bus.publish(Event::ModesChanged(vec![Mode::Locked]));
    report(&bus, IdleStage::Lock, true);
    assert_eq!(out(&mut rx).await, None);
}

#[spectra_core::rt::test]
async fn dpms_on_once() {
    let (bus, mut rx) = start("mode = \"timer\"");
    report(&bus, IdleStage::ScreensOff, true);
    assert_eq!(out(&mut rx).await, Some(Event::Dpms(false)));
    report(&bus, IdleStage::ScreensOff, true);
    assert_eq!(out(&mut rx).await, None);
    report(&bus, IdleStage::ScreensOff, false);
    assert_eq!(out(&mut rx).await, Some(Event::Dpms(true)));
    report(&bus, IdleStage::ScreensOff, false);
    assert_eq!(out(&mut rx).await, None);
}

#[spectra_core::rt::test]
async fn unknown_dpms_turns_on_at_first_report() {
    // A restarted daemon does not know whether the screens are off.
    let (bus, mut rx) = start("mode = \"timer\"");
    report(&bus, IdleStage::ScreensOff, false);
    assert_eq!(out(&mut rx).await, Some(Event::Dpms(true)));
    report(&bus, IdleStage::ScreensOff, false);
    assert_eq!(out(&mut rx).await, None);
    report(&bus, IdleStage::ScreensOff, true);
    assert_eq!(out(&mut rx).await, Some(Event::Dpms(false)));
}

#[spectra_core::rt::test]
async fn screens_off_waits_for_exception_end() {
    let (bus, mut rx) = start("mode = \"context\"");
    bus.publish(hold(true));
    report(&bus, IdleStage::ScreensOff, true);
    assert_eq!(out(&mut rx).await, None);
    bus.publish(hold(false));
    assert_eq!(out(&mut rx).await, Some(Event::Dpms(false)));
    bus.publish(hold(false));
    assert_eq!(out(&mut rx).await, None);
}

#[spectra_core::rt::test]
async fn mode_off_emits_nothing() {
    let (bus, mut rx) = start("mode = \"off\"");
    // Not even the first-report DPMS on: `off` leaves DPMS to other tools.
    report(&bus, IdleStage::ScreensOff, false);
    report(&bus, IdleStage::Lock, true);
    report(&bus, IdleStage::ScreensOff, true);
    assert_eq!(out(&mut rx).await, None);
}

#[spectra_core::rt::test]
async fn dpms_on_after_mode_change_while_off() {
    let (bus, mut rx) = start("mode = \"context\"");
    report(&bus, IdleStage::ScreensOff, true);
    assert_eq!(out(&mut rx).await, Some(Event::Dpms(false)));
    bus.publish(hold(true));
    assert_eq!(out(&mut rx).await, None);
    report(&bus, IdleStage::ScreensOff, false);
    assert_eq!(out(&mut rx).await, Some(Event::Dpms(true)));
}

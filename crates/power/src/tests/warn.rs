use super::*;
use crate::warn::duration;

#[spectra_core::rt::test]
async fn low_then_critical_once_per_discharge() {
    let mut r = start("", true);
    for p in [20.0, 15.0, 14.0, 10.0, 5.0, 4.0] {
        r.feed.send(discharging(p)).unwrap();
    }
    let evs = drain(&mut r.rx).await;
    assert_eq!(
        notices(&evs),
        ["Battery low · 15 %", "Battery critical · 5 %"]
    );
    // Plugging in rearms; the next discharge warns again.
    r.feed.send(charging(14.0)).unwrap();
    r.feed.send(discharging(14.0)).unwrap();
    assert_eq!(notices(&drain(&mut r.rx).await), ["Battery low · 14 %"]);
}

#[spectra_core::rt::test]
async fn a_jump_past_both_sends_only_critical() {
    let mut r = start("", true);
    r.feed.send(discharging(20.0)).unwrap();
    r.feed.send(discharging(3.0)).unwrap();
    r.feed.send(discharging(2.0)).unwrap();
    assert_eq!(notices(&drain(&mut r.rx).await), ["Battery critical · 3 %"]);
}

#[spectra_core::rt::test]
async fn the_daemon_start_warns_but_a_reload_does_not() {
    let mut r = start("", true);
    r.feed.send(discharging(10.0)).unwrap();
    assert_eq!(notices(&drain(&mut r.rx).await), ["Battery low · 10 %"]);
    let mut r = start("", false);
    r.feed.send(discharging(10.0)).unwrap();
    assert!(notices(&drain(&mut r.rx).await).is_empty());
    r.feed.send(discharging(5.0)).unwrap();
    assert_eq!(notices(&drain(&mut r.rx).await), ["Battery critical · 5 %"]);
}

#[spectra_core::rt::test]
async fn notify_off_and_charging_send_nothing() {
    let mut r = start("notify = false", true);
    r.feed.send(discharging(3.0)).unwrap();
    assert!(notices(&drain(&mut r.rx).await).is_empty());
    let mut r = start("", true);
    r.feed.send(charging(3.0)).unwrap();
    assert!(notices(&drain(&mut r.rx).await).is_empty());
}

#[test]
fn texts() {
    assert_eq!(duration(2280), "38 min");
    assert_eq!(duration(11520), "3 h 12 min");
    let mut i = PowerInfo::default();
    apply(&mut i, discharging(15.0));
    let (s, b) = crate::warn::text(crate::warn::Level::Low, &i);
    assert_eq!(
        (s.as_str(), b.as_str()),
        ("Battery low · 15 %", "About 38 min left. Plug in soon.")
    );
}

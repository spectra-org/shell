use super::*;
use spectra_core::model::{ModeView, Snapshot};
use spectra_core::rt::sync::broadcast;
use std::time::Duration;

fn cfg(t: &str) -> Config {
    toml::from_str(t).unwrap()
}

fn err(t: &str) -> String {
    format!("{:#}", cfg(t).validate().unwrap_err())
}

#[test]
fn config_defaults() {
    let c = cfg("");
    assert!(!c.widget.enable, "off unless enabled");
    assert_eq!(c.widget.monitor, "main");
    assert_eq!(c.widget.follow, Follow::Busy);
    assert!(c.widget.follow_monitors.is_empty());
    assert!(!c.widget.drift, "still by default");
    assert!(c.modes.is_empty());
    c.validate().unwrap();
    assert!(toml::from_str::<Config>("enable = true").is_err());
    assert!(toml::from_str::<Config>("[widget]\nlook = \"huge\"").is_err());
    assert!(toml::from_str::<Config>("[widget]\nfollow = \"always\"").is_err());
    assert!(toml::from_str::<Config>("[modes]\ngaming = \"dim\"").is_err());
    let c = cfg(
        "[widget]\nenable = true\nmonitor = \"right-of-main\"\nfollow = \"covered\"\n\
         follow_monitors = [\"main\"]\ndrift = true\n[modes]\ngaming = \"hidden\"",
    );
    c.validate().unwrap();
    assert!(c.widget.enable && c.widget.drift);
    assert_eq!(c.widget.follow, Follow::Covered);
    assert_eq!(c.modes["gaming"], ModeView::Hidden);
}

#[test]
fn validate_rejects() {
    let cases: &[(&str, &str)] = &[
        ("[widget]\nmonitor = \"\"", "clock: widget.monitor"),
        ("[widget]\nmonitor = \"desc:\"", "clock: widget.monitor"),
        (
            "[widget]\nfollow_monitors = [\"\"]",
            "clock: widget.follow_monitors",
        ),
        ("[modes]\nNope = \"hidden\"", "clock: modes"),
    ];
    for (t, want) in cases {
        let e = err(t);
        assert!(e.starts_with(want), "{t:?} -> {e:?}, want prefix {want:?}");
    }
}

#[test]
fn locked_hides_unless_set_normal() {
    let h = |t: &str| hidden_modes(&cfg(t));
    assert_eq!(h(""), vec![Mode::Locked]);
    assert_eq!(
        h("[modes]\ngaming = \"hidden\""),
        vec![Mode::Gaming, Mode::Locked]
    );
    assert!(h("[modes]\nlocked = \"normal\"").is_empty());
    assert_eq!(h("[modes]\nsharing = \"normal\""), vec![Mode::Locked]);
}

fn mon(name: &str) -> Monitor {
    Monitor {
        name: name.into(),
        width: 2560,
        height: 1440,
        active_ws: 1,
        description: format!("desc {name}"),
        ..Default::default()
    }
}

fn roles() -> Roles {
    Roles {
        main: Some("DP-1".into()),
        left_of_main: Some("DP-2".into()),
        right_of_main: Some("DP-3".into()),
        ..Default::default()
    }
}

#[test]
fn resolve_monitors() {
    let ms = [mon("DP-1"), mon("DP-2"), mon("DP-3")];
    let i = |t: &str| resolve::clock_info(&cfg(t), &ms, &roles(), false);
    let r = i("[widget]\nenable = true\nmonitor = \"right-of-main\"");
    assert!(r.widget.enable);
    assert_eq!(r.widget.monitor, "right-of-main");
    assert_eq!(r.widget.monitors, vec!["DP-3"]);
    assert_eq!(r.widget.follow, "busy");
    assert!(r.widget.follow_targets.is_empty());
    assert!(!r.widget.drift);
    // Nothing selected: the main monitor, as every widget.
    assert_eq!(
        i("[widget]\nmonitor = \"DP-9\"").widget.monitors,
        vec!["DP-1"]
    );
    let r = i("[widget]\nfollow = \"off\"\nfollow_monitors = [\"left-of-main\", \"main\"]");
    assert_eq!(r.widget.follow, "off");
    assert_eq!(r.widget.follow_monitors, vec!["left-of-main", "main"]);
    assert_eq!(r.widget.follow_targets, vec!["DP-2", "DP-1"]);
    assert!(resolve::clock_info(&cfg(""), &ms, &roles(), true).hidden);
}

#[test]
fn default_info_matches_default_config() {
    let mut want = ClockInfo::default();
    let got = resolve::clock_info(&Config::default(), &[], &Roles::default(), false);
    want.widget.monitors.clear();
    assert_eq!(got, want);
}

fn snap() -> Snapshot {
    Snapshot {
        monitors: vec![mon("DP-1"), mon("DP-3")],
        windows: vec![],
    }
}

async fn drain(rx: &mut broadcast::Receiver<Event>) -> Vec<ClockInfo> {
    let mut out = Vec::new();
    while let Ok(Ok(ev)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        if let Some(i) = ev.part::<ClockInfo>() {
            out.push(i.clone());
        }
    }
    out
}

fn start(c: Config) -> (Bus, broadcast::Receiver<Event>) {
    let bus = Bus::new();
    let rx = bus.subscribe();
    spectra_core::rt::spawn(run(bus.clone(), c));
    (bus, rx)
}

/// `clock.hidden` as the modes resolve it.
fn hidden(on: bool) -> Event {
    Event::Settings {
        feature: "clock".into(),
        values: [("hidden".to_string(), on.into())].into(),
    }
}

#[spectra_core::rt::test(paused)]
async fn hidden_follows_the_setting() {
    let (bus, mut rx) = start(cfg(""));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert!(!got[0].hidden);
    bus.publish(hidden(true));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert!(got[0].hidden);
    bus.publish(hidden(true));
    assert!(drain(&mut rx).await.is_empty(), "no change, no publish");
}

#[spectra_core::rt::test(paused)]
async fn monitors_follow_windows_and_roles() {
    let (bus, mut rx) = start(cfg("[widget]\nmonitor = \"right-of-main\""));
    drain(&mut rx).await;
    bus.publish(Event::WindowsChanged(snap()));
    assert!(drain(&mut rx).await.is_empty(), "no roles yet");
    bus.publish(Event::RolesChanged(roles()));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert_eq!(got[0].widget.monitors, vec!["DP-3"]);
}

#[test]
fn single_monitor_hide() {
    let i = |ms: &[Monitor]| {
        resolve::clock_info(
            &cfg("[widget]\nsingle_monitor = \"hide\""),
            ms,
            &roles(),
            false,
        )
        .widget
        .monitors
    };
    assert!(i(&[mon("DP-1")]).is_empty());
    assert_eq!(i(&[mon("DP-1"), mon("DP-2")]), vec!["DP-1"]);
}

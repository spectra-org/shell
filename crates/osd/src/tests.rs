use super::*;
use spectra_core::model::Snapshot;
use spectra_core::rt::sync::broadcast;
use std::sync::Arc;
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
    assert!(c.enable);
    assert_eq!(c.entries, vec!["volume", "brightness", "keyboard"]);
    assert_eq!(c.hide_delay_ms, 2000);
    assert_eq!(c.monitor, "focused");
    assert!(c.modes.is_empty());
    assert_eq!(c.look, OsdLook::Drawer);
    assert_eq!(c.orientation, OsdOrientation::Auto);
    assert!(c.hover);
    c.validate().unwrap();
    assert!(toml::from_str::<Config>("entriez = []").is_err());
    assert!(toml::from_str::<Config>("[modes]\nsharing = \"loud\"").is_err());
    cfg("entries = []\nhide_delay_ms = 200\n[modes]\nsharing = \"hidden\"\nlocked = \"normal\"")
        .validate()
        .unwrap();
}

#[test]
fn config_look_orientation() {
    for (t, want) in [
        ("drawer", OsdLook::Drawer),
        ("discs", OsdLook::Discs),
        ("card", OsdLook::Card),
        ("bare", OsdLook::Bare),
        ("sliders", OsdLook::Sliders),
    ] {
        assert_eq!(cfg(&format!("look = \"{t}\"")).look, want);
    }
    for (t, want) in [
        ("auto", OsdOrientation::Auto),
        ("vertical", OsdOrientation::Vertical),
        ("horizontal", OsdOrientation::Horizontal),
    ] {
        assert_eq!(cfg(&format!("orientation = \"{t}\"")).orientation, want);
    }
    assert!(toml::from_str::<Config>("look = \"pill\"").is_err());
    assert!(toml::from_str::<Config>("look = \"O1\"").is_err());
    assert!(toml::from_str::<Config>("orientation = \"diagonal\"").is_err());
    let i = resolve::osd_info(
        &cfg("look = \"bare\"\norientation = \"horizontal\""),
        &[],
        &roles(),
        false,
    );
    assert_eq!(i.look, OsdLook::Bare);
    assert_eq!(i.orientation, OsdOrientation::Horizontal);
    assert!(i.hover);
    assert!(!resolve::osd_info(&cfg("hover = false"), &[], &roles(), false).hover);
    assert!(toml::from_str::<Config>("hover = \"yes\"").is_err());
}

#[test]
fn validate_rejects() {
    let cases: &[(&str, &str)] = &[
        ("entries = [\"x\"]", "osd: entries"),
        ("hide_delay_ms = 100", "osd: hide_delay_ms"),
        ("hide_delay_ms = 30001", "osd: hide_delay_ms"),
        ("monitor = \"\"", "osd: monitor"),
        ("[modes]\nNope = \"hidden\"", "osd: modes"),
    ];
    for (t, want) in cases {
        let e = err(t);
        assert!(e.starts_with(want), "{t:?} -> {e:?}, want prefix {want:?}");
    }
}

fn mon(name: &str) -> Monitor {
    Monitor {
        name: name.into(),
        x: 0,
        width: 1,
        height: 1,
        active_ws: 1,
        special_ws: None,
        description: format!("desc {name}"),
        ..Default::default()
    }
}

fn roles() -> Roles {
    Roles {
        main: Some("DP-1".into()),
        comms: Some("DP-3".into()),
        media: None,
        ..Default::default()
    }
}

#[test]
fn resolve_targets() {
    let ms = [mon("DP-1"), mon("DP-3")];
    let t = |m: &str| resolve::osd_info(&cfg(&format!("monitor = \"{m}\"")), &ms, &roles(), false);
    assert_eq!(t("main").monitors, vec!["DP-1"]);
    assert!(t("all").monitors.is_empty());
    assert!(t("focused").monitors.is_empty());
    assert!(t("DP-9").monitors.is_empty());
    assert_eq!(t("desc:desc DP-3").monitors, vec!["DP-3"]);
    assert_eq!(t("main").monitor, "main");
}

fn snap() -> Snapshot {
    Snapshot {
        monitors: vec![mon("DP-1"), mon("DP-3")],
        windows: vec![],
    }
}

async fn drain(rx: &mut broadcast::Receiver<Event>) -> Vec<Arc<OsdInfo>> {
    let mut out = Vec::new();
    while let Ok(Ok(ev)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        if let Some(i) = ev.part::<OsdInfo>() {
            out.push(Arc::new(i.clone()));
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

#[spectra_core::rt::test(paused)]
async fn hidden_follows_the_setting() {
    let (bus, mut rx) = start(cfg("[modes]\nsharing = \"hidden\""));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert!(!got[0].hidden);
    bus.publish(hidden(false));
    assert!(drain(&mut rx).await.is_empty());
    bus.publish(hidden(true));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert!(got[0].hidden);
    bus.publish(hidden(false));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert!(!got[0].hidden);
}

#[spectra_core::rt::test(paused)]
async fn targets_follow_windows_and_roles() {
    let (bus, mut rx) = start(cfg("monitor = \"main\""));
    drain(&mut rx).await;
    bus.publish(Event::WindowsChanged(snap()));
    assert!(drain(&mut rx).await.is_empty());
    bus.publish(Event::RolesChanged(roles()));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert_eq!(got[0].monitors, vec!["DP-1"]);
}

/// `osd.hidden` as the modes resolve it.
fn hidden(on: bool) -> Event {
    Event::Settings {
        feature: "osd".into(),
        values: [("hidden".to_string(), on.into())].into(),
    }
}

#[test]
fn the_designs_slot_replaces_entries() {
    let mut c = cfg("entries = [\"mic\"]");
    assert_eq!(compute(&c, &[], &None, false).entries, ["mic"]);
    c.slot = Some(vec!["my-level".into(), "volume".into()]);
    assert_eq!(
        compute(&c, &[], &None, false).entries,
        ["my-level", "volume"]
    );
}

use super::*;
use spectra_core::model::Snapshot;
use spectra_core::rt::sync::broadcast;
use std::sync::Arc;
use std::time::Duration;

/// The media settings with `on` held, as the modes resolve them.
fn held(on: &[&str]) -> Event {
    Event::Settings {
        feature: "media".into(),
        values: on.iter().map(|k| (k.to_string(), true.into())).collect(),
    }
}

fn cfg(t: &str) -> Config {
    toml::from_str(t).unwrap()
}

fn err(t: &str) -> String {
    format!("{:#}", cfg(t).validate().unwrap_err())
}

#[test]
fn config_defaults() {
    let c = cfg("");
    c.validate().unwrap();
    let want = MediaInfo::default();
    let got = resolve::media_info(&c, &[], &Roles::default(), &Default::default(), false);
    assert_eq!(got, want);
    assert_eq!(c.widget.position.as_str(), want.widget.position);
    assert!(toml::from_str::<Config>("enabel = true").is_err());
    assert!(toml::from_str::<Config>("[widget]\nsizee = 1").is_err());
    assert!(toml::from_str::<Config>("[modes]\nsharing = \"loud\"").is_err());
}

#[test]
fn validate_rejects() {
    let cases: &[(&str, &str)] = &[
        ("player = \"prefer\"\nprefer = []", "media: prefer"),
        ("prefer = [\"\"]", "media: prefer"),
        ("[widget]\nmonitor = \"\"", "media: widget.monitor"),
        ("[widget]\nmonitor = \"desc:\"", "media: widget.monitor"),
        ("[widget]\nsize = 100", "media: widget.size"),
        ("[widget]\nsize = 1201", "media: widget.size"),
        (
            "[widget]\nfollow_monitors = [\"\"]",
            "media: widget.follow_monitors",
        ),
        (
            "[widget]\nfollow_monitors = [\"desc:\"]",
            "media: widget.follow_monitors",
        ),
        ("[modes]\nNope = \"hidden\"", "media: modes"),
    ];
    for (t, want) in cases {
        let e = err(t);
        assert!(e.starts_with(want), "{t:?} -> {e:?}, want prefix {want:?}");
    }
    assert!(toml::from_str::<Config>("[widget]\nposition = \"left\"").is_err());
    cfg("player = \"prefer\"\nprefer = [\"YT Music\"]\n[widget]\nsize = 160\nposition = \"center\"\n[modes]\nlocked = \"hidden\"")
        .validate()
        .unwrap();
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

fn roles(media: Option<&str>) -> Roles {
    Roles {
        main: Some("DP-1".into()),
        comms: Some("DP-3".into()),
        media: media.map(Into::into),
        ..Default::default()
    }
}

#[test]
fn widget_monitor_resolves() {
    let ms = [mon("DP-1"), mon("DP-2"), mon("DP-3")];
    let r = roles(Some("DP-2"));
    let t = |t: &str| {
        resolve::media_info(&cfg(t), &ms, &r, &Default::default(), false)
            .widget
            .monitors
    };
    assert_eq!(t(""), vec!["DP-2"]);
    assert_eq!(t("[widget]\nmonitor = \"DP-3\""), vec!["DP-3"]);
    assert_eq!(t("[widget]\nmonitor = \"desc:desc DP-3\""), vec!["DP-3"]);
    assert_eq!(
        t("[widget]\nmonitor = \"desc:desc DP\""),
        vec!["DP-1", "DP-2", "DP-3"]
    );
}

#[test]
fn widget_monitor_falls_back_to_main() {
    let t = |ms: &[Monitor]| {
        resolve::media_info(&cfg(""), ms, &roles(None), &Default::default(), false)
            .widget
            .monitors
    };
    assert_eq!(t(&[mon("DP-1"), mon("DP-3")]), vec!["DP-1"]);
    assert!(t(&[mon("DP-3")]).is_empty());
}

fn snap() -> Snapshot {
    Snapshot {
        monitors: vec![mon("DP-1"), mon("DP-2")],
        windows: vec![],
    }
}

async fn drain(rx: &mut broadcast::Receiver<Event>) -> Vec<Arc<MediaInfo>> {
    let mut out = Vec::new();
    while let Ok(Ok(ev)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        if let Some(i) = ev.part::<MediaInfo>() {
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
async fn hidden_follows_modes() {
    let (bus, mut rx) = start(cfg("[modes]\nsharing = \"hidden\""));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert!(!got[0].hidden);
    bus.publish(held(&[]));
    assert!(drain(&mut rx).await.is_empty());
    bus.publish(held(&["hidden"]));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert!(got[0].hidden);
    bus.publish(held(&[]));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert!(!got[0].hidden);
}

#[spectra_core::rt::test(paused)]
async fn pause_follows_lock_and_dpms() {
    let (bus, mut rx) = start(cfg("pause_on_lock = true\npause_on_idle = true"));
    drain(&mut rx).await;
    let mut step = async |ev: Event| {
        bus.publish(ev);
        let got = drain(&mut rx).await;
        assert_eq!(got.len(), 1);
        got[0].pause
    };
    assert!(step(held(&["paused"])).await);
    assert!(!step(held(&[])).await);
    assert!(step(Event::Dpms(false)).await);
    assert!(!step(Event::Dpms(true)).await);

    let (bus, mut rx) = start(cfg(""));
    drain(&mut rx).await;
    bus.publish(Event::Dpms(false));
    let got = drain(&mut rx).await;
    assert!(got.iter().all(|i| !i.pause));
}

#[spectra_core::rt::test(paused)]
async fn monitors_follow_windows_and_roles() {
    let (bus, mut rx) = start(cfg(""));
    drain(&mut rx).await;
    bus.publish(Event::WindowsChanged(snap()));
    assert!(drain(&mut rx).await.is_empty());
    bus.publish(Event::RolesChanged(roles(Some("DP-2"))));
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    assert_eq!(got[0].widget.monitors, vec!["DP-2"]);
}

#[test]
fn widget_follow_config() {
    assert!(toml::from_str::<Config>("[widget]\nfollow = \"always\"").is_err());
    assert!(toml::from_str::<Config>("[widget]\nfollow_monitors = \"DP-1\"").is_err());
    let ms = [mon("DP-1"), mon("DP-2"), mon("DP-3")];
    let r = roles(Some("DP-2"));
    let w = |t: &str| resolve::media_info(&cfg(t), &ms, &r, &Default::default(), false).widget;
    let d = w("");
    assert_eq!(d.follow, "covered");
    assert!(d.follow_monitors.is_empty());
    assert!(d.follow_targets.is_empty());
    let c = cfg(
        "[widget]\nfollow = \"busy\"\nfollow_monitors = [\"comms\", \"DP-9\", \"main\", \"comms\"]",
    );
    c.validate().unwrap();
    let got = resolve::media_info(&c, &ms, &r, &Default::default(), false).widget;
    assert_eq!(got.follow, "busy");
    assert_eq!(got.follow_monitors, vec!["comms", "DP-9", "main", "comms"]);
    assert_eq!(got.follow_targets, vec!["DP-3", "DP-1"]);
    assert_eq!(w("[widget]\nfollow = \"off\"").follow, "off");
}

#[test]
fn widget_place_config() {
    let w = |t: &str| {
        let c = cfg(t);
        c.validate().unwrap();
        resolve::media_info(&c, &[], &Roles::default(), &Default::default(), false).widget
    };
    let d = w("");
    assert_eq!((d.place.as_str(), d.dock.as_str()), ("float", "panel"));
    let got = w("[widget]\nplace = \"dock\"\ndock = \"card\"");
    assert_eq!((got.place.as_str(), got.dock.as_str()), ("dock", "card"));
    assert!(toml::from_str::<Config>("[widget]\nplace = \"bar\"").is_err());
    let e = err("[widget]\nplace = \"dock\"\nposition = \"center\"");
    assert!(e.starts_with("media: widget.place"), "{e}");
}

#[test]
fn widget_switcher_config() {
    let w = |t: &str| {
        let c = cfg(t);
        c.validate().unwrap();
        resolve::media_info(&c, &[], &Roles::default(), &Default::default(), false).widget
    };
    assert_eq!(w("").switcher, "bubbles");
    for s in [
        "header", "tabs", "bubbles", "chips", "dots", "below", "pill",
    ] {
        assert_eq!(w(&format!("[widget]\nswitcher = \"{s}\"")).switcher, s);
    }
    assert!(toml::from_str::<Config>("[widget]\nswitcher = \"menu\"").is_err());
    assert!(toml::from_str::<Config>("[widget]\nswitcher = true").is_err());
}

#[test]
fn widget_look_config() {
    let w = |t: &str| {
        let c = cfg(t);
        c.validate().unwrap();
        resolve::media_info(&c, &[], &Roles::default(), &Default::default(), false).widget
    };
    assert_eq!(w("").look, "app");
    for l in ["cover", "app", "lyrics"] {
        assert_eq!(w(&format!("[widget]\nlook = \"{l}\"")).look, l);
    }
    assert!(toml::from_str::<Config>("[widget]\nlook = \"hero\"").is_err());
}

#[test]
fn widget_lyrics_config() {
    let w = |t: &str| {
        let c = cfg(t);
        c.validate().unwrap();
        resolve::media_info(&c, &[], &Roles::default(), &Default::default(), false).widget
    };
    assert!(w("").lyrics, "076: on by default");
    assert!(!w("[widget]\nlyrics = false").lyrics);
    assert!(toml::from_str::<Config>("[widget]\nlyrics = \"yes\"").is_err());
}

#[test]
fn widget_shuffle_config() {
    let w = |t: &str| {
        let c = cfg(t);
        c.validate().unwrap();
        resolve::media_info(&c, &[], &Roles::default(), &Default::default(), false).widget
    };
    assert!(!w("").shuffle, "you, 2026-11-21: off by default");
    assert!(w("[widget]\nshuffle = true").shuffle);
    assert!(toml::from_str::<Config>("[widget]\nshuffle = \"yes\"").is_err());
}

#[test]
fn widget_spoken_bar_config() {
    let w = |t: &str| {
        let c = cfg(t);
        c.validate().unwrap();
        resolve::media_info(&c, &[], &Roles::default(), &Default::default(), false).widget
    };
    assert_eq!(w("").spoken_bar, "chapter", "you, 2026-11-24: AW1");
    for v in ["chapter", "book", "plain", "auto", "marked"] {
        assert_eq!(w(&format!("[widget]\nspoken_bar = \"{v}\"")).spoken_bar, v);
    }
    assert!(toml::from_str::<Config>("[widget]\nspoken_bar = \"ticks\"").is_err());
}

#[test]
fn widget_single_monitor_hide() {
    let t = |c: &str, ms: &[Monitor]| {
        resolve::media_info(&cfg(c), ms, &roles(None), &Default::default(), false)
            .widget
            .monitors
    };
    let hide = "[widget]\nsingle_monitor = \"hide\"";
    assert!(t(hide, &[mon("DP-1")]).is_empty());
    assert_eq!(t(hide, &[mon("DP-1"), mon("DP-3")]), vec!["DP-1"]);
    assert_eq!(t("", &[mon("DP-1")]), vec!["DP-1"]);
}

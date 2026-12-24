use super::*;
use spectra_core::model::{
    LockAtOnce, LockBatteryLook, LockFade, LockLayout, LockMotion, LockPrivacy, LockRequest,
    LockView, LockWidgets, Snapshot,
};
use spectra_core::rt::sync::broadcast;
use std::path::PathBuf;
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
    assert!(!c.at_start);
    assert_eq!(c.at_start_marker, None);
    assert_eq!(c.entries, vec!["clock", "date", "password"]);
    assert_eq!(c.background, "wallpaper");
    assert_eq!(c.color, "#000000");
    assert_eq!(c.blur, 32);
    assert_eq!(c.input, "main");
    assert_eq!(c.pam_dir, None);
    assert!(c.on_lock.is_empty());
    assert!(c.on_unlock.is_empty());
    assert!(c.before_sleep);
    assert_eq!(c.sleep_wait_ms, 4000);
    assert!(c.first_start);
    assert!(c.monitors.is_empty());
    assert!(c.animation);
    assert_eq!(c.lock_from, LockFade::Desktop);
    assert_eq!(c.unlock_to, LockFade::Desktop);
    assert_eq!(c.animation_look, LockMotion::Blur);
    assert_eq!(c.base(), LockView::default());
    c.validate().unwrap();
    assert!(toml::from_str::<Config>("entriez = []").is_err());
    assert!(toml::from_str::<Config>("[[monitors]]\nmatch = \"DP-1\"\nfoo = 1").is_err());
}

#[test]
fn animation_keys_parse() {
    let c = cfg("animation = false\nlock_from = \"black\"\nunlock_to = \"black\"");
    assert!(!c.animation);
    assert_eq!(c.lock_from, LockFade::Black);
    assert_eq!(c.unlock_to, LockFade::Black);
    let i = resolve::lock_info(&c, &[], &Roles::default());
    assert!(!i.animation);
    assert_eq!(i.lock_from, LockFade::Black);
    assert_eq!(i.unlock_to, LockFade::Black);
}

#[test]
fn animation_keys_reject() {
    assert!(toml::from_str::<Config>("lock_from = \"fade\"").is_err());
    assert!(toml::from_str::<Config>("unlock_to = 1").is_err());
    assert!(toml::from_str::<Config>("animation_look = \"zoom\"").is_err());
}

// Blur (default) or push, passed to the shell as is.
#[test]
fn animation_look_parses() {
    let c = cfg("animation_look = \"push\"");
    assert_eq!(c.animation_look, LockMotion::Push);
    let i = resolve::lock_info(&c, &[], &Roles::default());
    assert_eq!(i.animation_look, LockMotion::Push);
    assert_eq!(
        cfg("animation_look = \"blur\"").animation_look,
        LockMotion::Blur
    );
}

// Cards by default, a privacy level per entry merged over the defaults.
#[test]
fn widgets_and_privacy() {
    let c = cfg("entries = [\"clock\", \"media\", \"notifications\", \"battery\", \"password\"]");
    c.validate().unwrap();
    assert_eq!(c.widgets, LockWidgets::Cards);
    let i = resolve::lock_info(&c, &[], &Roles::default());
    assert_eq!(i.widgets, LockWidgets::Cards);
    assert_eq!(i.privacy["media"], LockPrivacy::Full);
    assert_eq!(i.privacy["weather"], LockPrivacy::Full);
    assert_eq!(i.privacy["calendar"], LockPrivacy::Full);
    assert_eq!(i.privacy["notifications"], LockPrivacy::Glance);
    assert_eq!(i.privacy["battery"], LockPrivacy::Full);

    let c = cfg("widgets = \"chips\"\n[privacy]\nmedia = \"glance\"\ncalendar = \"hidden\"");
    c.validate().unwrap();
    let i = resolve::lock_info(&c, &[], &Roles::default());
    assert_eq!(i.widgets, LockWidgets::Chips);
    assert_eq!(i.privacy["media"], LockPrivacy::Glance);
    assert_eq!(i.privacy["calendar"], LockPrivacy::Hidden);
    assert_eq!(i.privacy["notifications"], LockPrivacy::Glance);

    assert!(toml::from_str::<Config>("widgets = \"tiles\"").is_err());
    assert!(toml::from_str::<Config>("[privacy]\nmedia = \"some\"").is_err());
    assert!(err("[privacy]\nclock = \"full\"").starts_with("lock: privacy"));
}

// `[lock.battery] look`: the Devices card by default, the Power card as an option.
#[test]
fn battery_look() {
    let c = cfg("");
    assert_eq!(c.battery.look, LockBatteryLook::Devices);
    let i = resolve::lock_info(&c, &[], &Roles::default());
    assert_eq!(i.battery.look, LockBatteryLook::Devices);
    let c = cfg("[battery]\nlook = \"power\"");
    let i = resolve::lock_info(&c, &[], &Roles::default());
    assert_eq!(i.battery.look, LockBatteryLook::Power);
    assert!(toml::from_str::<Config>("[battery]\nlook = \"rings\"").is_err());
    assert!(toml::from_str::<Config>("[battery]\nshape = \"power\"").is_err());
}

#[test]
fn debug_parses() {
    assert!(!cfg("").debug);
    let c = cfg("debug = true");
    assert!(c.debug);
    assert!(resolve::lock_info(&c, &[], &Roles::default()).debug);
}

#[test]
fn layout_parses() {
    assert_eq!(cfg("").layout, LockLayout::Split);
    let c = cfg("layout = \"split\"");
    let i = resolve::lock_info(&c, &[], &Roles::default());
    assert_eq!(i.layout, LockLayout::Split);
    assert!(toml::from_str::<Config>("layout = \"card\"").is_err());
    // The removed column layout names the way out.
    let e = toml::from_str::<Config>("layout = \"column\"")
        .unwrap_err()
        .to_string();
    assert!(e.contains("was removed") && e.contains("split"), "{e}");
}

#[test]
fn validate_rejects() {
    let cases: &[(&str, &str)] = &[
        ("entries = [\"nope\"]", "lock: entries"),
        ("blur = 65", "lock: blur"),
        ("sleep_wait_ms = 4501", "lock: sleep_wait_ms"),
        ("on_lock = [[]]", "lock: on_lock"),
        ("on_unlock = [[]]", "lock: on_unlock"),
        ("background = \"rel.jpg\"", "lock: background"),
        ("color = \"red\"", "lock: color"),
        ("input = \"\"", "lock: input"),
        ("input = \"desc:\"", "lock: input"),
        ("pam_dir = \"pam.d\"", "lock: pam_dir"),
        ("[[monitors]]\nmatch = \"desc:\"", "lock.monitors[0]: match"),
        ("[[monitors]]\nmatch = \"\"", "lock.monitors[0]: match"),
        (
            "[[monitors]]\nmatch = \"DP-1\"\nblur = 99",
            "lock.monitors[0]: blur",
        ),
    ];
    for (t, want) in cases {
        let e = err(t);
        assert!(e.starts_with(want), "{t:?} -> {e:?}, want prefix {want:?}");
    }
    cfg("background = \"/img/a.jpg\"\nblur = 0\nsleep_wait_ms = 4500\ninput = \"desc:AOC\"")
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

fn roles() -> Roles {
    Roles {
        main: Some("DP-1".into()),
        comms: Some("DP-3".into()),
        media: None,
        ..Default::default()
    }
}

#[test]
fn resolve_views_and_input() {
    let ms = [mon("DP-1"), mon("DP-3")];
    let over = "[[monitors]]\nmatch = \"comms\"\nentries = [\"clock\"]";
    let i = resolve::lock_info(&cfg(over), &ms, &roles());
    assert_eq!(i.monitors["DP-3"].entries, vec!["clock"]);
    assert_eq!(i.monitors["DP-1"], i.default);
    assert_eq!(i.input_monitors, vec!["DP-1"]);
    let i = resolve::lock_info(&cfg(&format!("input = \"all\"\n{over}")), &ms, &roles());
    assert!(i.input_monitors.is_empty());
    let i = resolve::lock_info(&cfg("input = \"focused\""), &ms, &roles());
    assert!(i.input_monitors.is_empty());
    let i = resolve::lock_info(&cfg("input = \"DP-9\""), &ms, &roles());
    assert!(i.input_monitors.is_empty());
    let i = resolve::lock_info(&cfg("input = \"desc:desc DP-3\""), &ms, &roles());
    assert_eq!(i.input_monitors, vec!["DP-3"]);
    let i = resolve::lock_info(&cfg("input = \"media\""), &ms, &roles());
    assert!(i.input_monitors.is_empty());
}

fn snap() -> Snapshot {
    Snapshot {
        monitors: vec![mon("DP-1"), mon("DP-3")],
        windows: vec![],
    }
}

/// Lock-relevant events published by the module, until 100 ms of quiet.
async fn drain(rx: &mut broadcast::Receiver<Event>) -> Vec<Event> {
    let mut out = Vec::new();
    while let Ok(Ok(ev)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        if ev.part::<LockRequest>().is_some()
            || ev.part::<LockInfo>().is_some()
            || ev.part::<LockAtOnce>().is_some()
        {
            out.push(ev);
        }
    }
    out
}

fn wanted(evs: &[Event]) -> Vec<bool> {
    evs.iter()
        .filter_map(|e| e.part::<LockRequest>().map(|w| w.0))
        .collect()
}

fn start(c: Config, sleep: Option<Sleep>) -> (Bus, broadcast::Receiver<Event>) {
    let bus = Bus::new();
    let rx = bus.subscribe();
    spectra_core::rt::spawn(run(bus.clone(), c, sleep));
    (bus, rx)
}

#[spectra_core::rt::test(paused)]
async fn info_published_on_start_and_change() {
    let (bus, mut rx) = start(cfg(""), None);
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 1);
    bus.publish(Event::WindowsChanged(snap()));
    assert!(drain(&mut rx).await.is_empty());
    bus.publish(Event::RolesChanged(roles()));
    let got = drain(&mut rx).await;
    let [e] = got.as_slice() else {
        panic!("{got:?}")
    };
    let Some(i) = e.part::<LockInfo>() else {
        panic!("{got:?}")
    };
    assert_eq!(i.input_monitors, vec!["DP-1"]);
    bus.publish(Event::RolesChanged(roles()));
    assert!(drain(&mut rx).await.is_empty());
}

#[spectra_core::rt::test(paused)]
async fn request_publishes_wanted_once() {
    let (bus, mut rx) = start(cfg(""), None);
    drain(&mut rx).await;
    bus.publish(Event::LockRequest);
    bus.publish(Event::LockRequest);
    assert_eq!(wanted(&drain(&mut rx).await), vec![true]);
    bus.publish(Event::LockChanged(true));
    assert_eq!(wanted(&drain(&mut rx).await), vec![false]);
}

// A slow logind never holds the daemon's start; the lock module waits
// for it itself and still sees what was published meanwhile.
#[spectra_core::rt::test(paused)]
async fn waits_for_logind_without_missing_events() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (tx, sleep) = spectra_core::rt::sync::oneshot::channel::<Option<Sleep>>();
    spectra_core::rt::spawn(run_with(bus.clone(), cfg(""), async move {
        sleep.await.ok().flatten()
    }));
    bus.publish(Event::LockRequest);
    assert!(drain(&mut rx).await.is_empty(), "nothing before logind");
    tx.send(None).ok();
    let got = drain(&mut rx).await;
    assert!(
        got.first().and_then(|e| e.part::<LockInfo>()).is_some(),
        "{got:?}"
    );
    assert_eq!(wanted(&got), vec![true]);
}

#[spectra_core::rt::test(paused)]
async fn request_while_locked_ignored() {
    let (bus, mut rx) = start(cfg(""), None);
    drain(&mut rx).await;
    bus.publish(Event::LockChanged(true));
    assert!(wanted(&drain(&mut rx).await).is_empty());
    bus.publish(Event::LockRequest);
    assert!(wanted(&drain(&mut rx).await).is_empty());
}

#[spectra_core::rt::test(paused)]
async fn disabled_ignores_requests() {
    let (bus, mut rx) = start(cfg("enable = false"), None);
    let got = drain(&mut rx).await;
    let [e] = got.as_slice() else {
        panic!("{got:?}")
    };
    let Some(i) = e.part::<LockInfo>() else {
        panic!("{got:?}")
    };
    assert!(!i.enable);
    bus.publish(Event::LockRequest);
    assert!(wanted(&drain(&mut rx).await).is_empty());
}

#[spectra_core::rt::test]
async fn commands_run_on_edges() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("out");
    let f = file.display();
    let c = cfg(&format!(
        "on_lock = [[\"sh\", \"-c\", \"echo L >> {f}\"]]\n\
         on_unlock = [[\"sh\", \"-c\", \"echo U >> {f}\"]]"
    ));
    let (bus, mut rx) = start(c, None);
    drain(&mut rx).await;
    bus.publish(Event::LockChanged(true));
    bus.publish(Event::LockChanged(true));
    bus.publish(Event::LockChanged(false));
    spectra_core::rt::time::sleep(Duration::from_millis(500)).await;
    assert_eq!(std::fs::read_to_string(&file).unwrap(), "L\nU\n");
}

#[spectra_core::rt::test]
async fn command_spawn_error_does_not_stop_others() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("out");
    let f = file.display();
    let c = cfg(&format!(
        "on_lock = [[\"/nonexistent/spectra-test-bin\"], [\"sh\", \"-c\", \"echo L >> {f}\"]]"
    ));
    let (bus, mut rx) = start(c, None);
    drain(&mut rx).await;
    bus.publish(Event::LockChanged(true));
    spectra_core::rt::time::sleep(Duration::from_millis(500)).await;
    assert_eq!(std::fs::read_to_string(&file).unwrap(), "L\n");
}

fn fake_sleep() -> (Sleep, mpsc::Sender<bool>, mpsc::Receiver<SleepCmd>) {
    let (sig_tx, signals) = mpsc::channel(8);
    let (cmds, cmd_rx) = mpsc::channel(8);
    (Sleep { signals, cmds }, sig_tx, cmd_rx)
}

/// Next LockWanted, without timeouts (they would auto-advance paused time).
async fn next_wanted(rx: &mut broadcast::Receiver<Event>) -> bool {
    loop {
        if let Some(w) = rx.recv().await.unwrap().part::<LockRequest>() {
            return w.0;
        }
    }
}

async fn settle() {
    for _ in 0..20 {
        spectra_core::rt::yield_now().await;
    }
}

#[spectra_core::rt::test(paused)]
async fn sleep_locks_then_releases() {
    let (sleep, sig, mut cmds) = fake_sleep();
    let (bus, mut rx) = start(cfg(""), Some(sleep));
    settle().await;
    sig.send(true).await.unwrap();
    assert!(next_wanted(&mut rx).await);
    settle().await;
    assert!(cmds.try_recv().is_err(), "no Release before locked");
    bus.publish(Event::LockChanged(true));
    assert_eq!(cmds.recv().await, Some(SleepCmd::Release));
    assert!(!next_wanted(&mut rx).await);
    sig.send(false).await.unwrap();
    assert_eq!(cmds.recv().await, Some(SleepCmd::Inhibit));
}

#[spectra_core::rt::test(paused)]
async fn sleep_times_out() {
    let (sleep, sig, mut cmds) = fake_sleep();
    let (_bus, mut rx) = start(cfg(""), Some(sleep));
    settle().await;
    sig.send(true).await.unwrap();
    assert!(next_wanted(&mut rx).await);
    spectra_core::rt::time::advance(Duration::from_millis(3999)).await;
    settle().await;
    assert!(cmds.try_recv().is_err(), "no Release before sleep_wait_ms");
    spectra_core::rt::time::advance(Duration::from_millis(1)).await;
    settle().await;
    assert_eq!(cmds.try_recv().ok(), Some(SleepCmd::Release));
}

#[spectra_core::rt::test(paused)]
async fn sleep_when_already_locked_releases_at_once() {
    let (sleep, sig, mut cmds) = fake_sleep();
    let (bus, mut rx) = start(cfg(""), Some(sleep));
    settle().await;
    bus.publish(Event::LockChanged(true));
    settle().await;
    sig.send(true).await.unwrap();
    settle().await;
    assert_eq!(cmds.try_recv().ok(), Some(SleepCmd::Release));
    assert!(wanted(&drain(&mut rx).await).is_empty());
}

#[spectra_core::rt::test(paused)]
async fn sleep_disabled_releases_once_and_ignores_signals() {
    for t in ["before_sleep = false", "enable = false"] {
        let (sleep, sig, mut cmds) = fake_sleep();
        let (_bus, mut rx) = start(cfg(t), Some(sleep));
        settle().await;
        assert_eq!(cmds.try_recv().ok(), Some(SleepCmd::Release), "{t}");
        sig.send(true).await.unwrap();
        sig.send(false).await.unwrap();
        assert!(wanted(&drain(&mut rx).await).is_empty(), "{t}");
        assert!(cmds.try_recv().is_err(), "{t}");
    }
}

#[spectra_core::rt::test(paused)]
async fn lock_failed_clears_request() {
    let (bus, mut rx) = start(cfg(""), None);
    drain(&mut rx).await;
    bus.publish(Event::Client(ClientMsg::LockFailed));
    assert!(
        wanted(&drain(&mut rx).await).is_empty(),
        "nothing wanted yet"
    );
    bus.publish(Event::LockRequest);
    assert_eq!(wanted(&drain(&mut rx).await), vec![true]);
    bus.publish(Event::Client(ClientMsg::LockFailed));
    assert_eq!(wanted(&drain(&mut rx).await), vec![false]);
    bus.publish(Event::LockRequest);
    assert_eq!(wanted(&drain(&mut rx).await), vec![true]);
}

#[spectra_core::rt::test(paused)]
async fn unlocked_report_keeps_request() {
    let (bus, mut rx) = start(cfg(""), None);
    drain(&mut rx).await;
    bus.publish(Event::LockRequest);
    assert_eq!(wanted(&drain(&mut rx).await), vec![true]);
    // Sent by every shell on connect: must not drop the pending request.
    bus.publish(Event::LockChanged(false));
    assert!(wanted(&drain(&mut rx).await).is_empty());
}

fn with_marker(t: &str, marker: &Path) -> Config {
    let mut c = cfg(t);
    c.at_start_marker = Some(marker.to_path_buf());
    c
}

#[spectra_core::rt::test(paused)]
async fn at_start_requests_once() {
    let dir = tempfile::tempdir().unwrap();
    let marker = dir.path().join("spectra/locked-at-start-sig");
    let (bus, mut rx) = start(with_marker("at_start = true", &marker), None);
    assert_eq!(wanted(&drain(&mut rx).await), vec![true]);
    assert!(!marker.exists());
    bus.publish(Event::LockChanged(true));
    drain(&mut rx).await;
    assert!(marker.exists());
    let (_bus, mut rx) = start(with_marker("at_start = true", &marker), None);
    assert!(wanted(&drain(&mut rx).await).is_empty());
}

#[spectra_core::rt::test(paused)]
async fn restart_before_lock_requests_again() {
    let dir = tempfile::tempdir().unwrap();
    let marker = dir.path().join("spectra/locked-at-start-sig");
    let (bus, mut rx) = start(with_marker("at_start = true", &marker), None);
    assert_eq!(wanted(&drain(&mut rx).await), vec![true]);
    drop(bus);
    let (_bus, mut rx) = start(with_marker("at_start = true", &marker), None);
    assert_eq!(wanted(&drain(&mut rx).await), vec![true]);
    assert!(!marker.exists());
}

#[spectra_core::rt::test(paused)]
async fn at_start_without_marker_locks_every_start() {
    for _ in 0..2 {
        let (_bus, mut rx) = start(cfg("at_start = true"), None);
        assert_eq!(wanted(&drain(&mut rx).await), vec![true]);
    }
}

#[spectra_core::rt::test(paused)]
async fn at_start_marker_write_failure_does_not_affect_lock() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("f");
    std::fs::write(&file, "").unwrap();
    // The parent "directory" is a file, so creating the marker fails.
    let (bus, mut rx) = start(with_marker("at_start = true", &file.join("m")), None);
    assert_eq!(wanted(&drain(&mut rx).await), vec![true]);
    bus.publish(Event::LockChanged(true));
    assert_eq!(wanted(&drain(&mut rx).await), vec![false]);
}

#[spectra_core::rt::test(paused)]
async fn at_start_off_does_nothing() {
    let dir = tempfile::tempdir().unwrap();
    let marker = dir.path().join("m");
    let (_bus, mut rx) = start(with_marker("", &marker), None);
    assert!(wanted(&drain(&mut rx).await).is_empty());
    assert!(!marker.exists());
}

#[spectra_core::rt::test(paused)]
async fn at_start_disabled_lock_does_nothing() {
    let dir = tempfile::tempdir().unwrap();
    let marker = dir.path().join("m");
    let (_bus, mut rx) = start(
        with_marker("enable = false\nat_start = true", &marker),
        None,
    );
    assert!(wanted(&drain(&mut rx).await).is_empty());
    assert!(!marker.exists());
}

#[test]
fn marker_path() {
    let rt = Path::new("/run/user/1000");
    assert_eq!(
        at_start_marker(Some(rt), Some("abc_1")),
        Some(PathBuf::from(
            "/run/user/1000/spectra/locked-at-start-abc_1"
        ))
    );
    assert_eq!(at_start_marker(Some(rt), None), None);
    assert_eq!(at_start_marker(None, Some("abc_1")), None);
}

#[test]
fn accepts_weather_entry() {
    cfg("entries = [\"weather\"]").validate().unwrap();
    cfg("[[monitors]]\nmatch = \"comms\"\nentries = [\"clock\", \"weather\"]")
        .validate()
        .unwrap();
    assert!(!cfg("").entries.contains(&"weather".to_string()));
}

#[test]
fn accepts_calendar_entry() {
    cfg("entries = [\"clock\", \"calendar\"]")
        .validate()
        .unwrap();
    assert!(!cfg("").entries.contains(&"calendar".to_string()));
}

#[test]
fn unknown_entries_are_dropped_with_warnings() {
    let mut c = cfg(concat!(
        "entries = [\"clock\", \"home\", \"password\"]\n",
        "[[monitors]]\nmatch = \"comms\"\nentries = [\"clokc\", \"date\"]\n",
        "[[monitors]]\nmatch = \"DP-2\"\n",
    ));
    let w = c.drop_unknown_entries();
    assert_eq!(
        w,
        [
            "lock: unknown entry \"home\" (left out)",
            "lock.monitors[0]: unknown entry \"clokc\" (left out)",
        ]
    );
    assert_eq!(c.entries, ["clock", "password"]);
    assert_eq!(c.monitors[0].entries, Some(vec!["date".to_string()]));
    assert_eq!(c.monitors[1].entries, None);
    c.validate().unwrap();
    assert!(cfg("").drop_unknown_entries().is_empty());
}

async fn probed(upower: bool) -> LockInfo {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    spectra_core::rt::spawn(run_probed(
        bus.clone(),
        cfg("entries = [\"clock\", \"battery\", \"password\"]"),
        std::future::ready(None),
        std::future::ready(upower),
    ));
    let got = drain(&mut rx).await;
    let Some(i) = got.first().and_then(|e| e.part::<LockInfo>()) else {
        panic!("{got:?}")
    };
    i.clone()
}

// Without UPower on the system bus (a desktop) the battery entry stays, so
// the phone in reach still shows in it (170 PL2); `upower: false` tells the
// shell never to start Quickshell's UPower service (it logs "Could not
// start UPower" on every shell start).
#[spectra_core::rt::test(paused)]
async fn probed_without_upower_keeps_battery_and_says_so() {
    let i = probed(false).await;
    assert_eq!(i.default.entries, vec!["clock", "battery", "password"]);
    assert!(!i.upower);
}

#[spectra_core::rt::test(paused)]
async fn probed_with_upower_says_so() {
    assert!(probed(true).await.upower);
}

#[test]
fn fingerprint_key() {
    use spectra_core::model::FingerprintMode;
    assert_eq!(cfg("").fingerprint, FingerprintMode::Auto);
    assert_eq!(
        cfg("fingerprint = \"off\"").fingerprint,
        FingerprintMode::Off
    );
    assert_eq!(
        cfg("fingerprint = \"auto\"").fingerprint,
        FingerprintMode::Auto
    );
    assert!(toml::from_str::<Config>("fingerprint = \"on\"").is_err());
    assert!(toml::from_str::<Config>("fingerprint = true").is_err());
}

fn at_once(evs: &[Event]) -> Vec<bool> {
    evs.iter()
        .filter_map(|e| e.part::<LockAtOnce>().map(|w| w.0))
        .collect()
}

// A lock for a sleep shows whole at once until the wake.
#[spectra_core::rt::test(paused)]
async fn sleep_lock_is_at_once_until_the_wake() {
    let (sleep, sig, mut cmds) = fake_sleep();
    let (bus, mut rx) = start(cfg(""), Some(sleep));
    settle().await;
    assert!(at_once(&drain(&mut rx).await).is_empty(), "off at start");
    sig.send(true).await.unwrap();
    let got = drain(&mut rx).await;
    assert_eq!(at_once(&got), vec![true], "{got:?}");
    assert_eq!(wanted(&got), vec![true]);
    bus.publish(Event::LockChanged(true));
    assert_eq!(cmds.recv().await, Some(SleepCmd::Release));
    sig.send(false).await.unwrap();
    assert_eq!(at_once(&drain(&mut rx).await), vec![false]);
}

// Already locked (the lock-in done): sleep goes at once, and a lock still
// in its lock-in is told to show whole.
#[spectra_core::rt::test(paused)]
async fn sleep_while_locked_is_at_once_too() {
    let (sleep, sig, mut cmds) = fake_sleep();
    let (bus, mut rx) = start(cfg(""), Some(sleep));
    settle().await;
    bus.publish(Event::LockChanged(true));
    drain(&mut rx).await;
    sig.send(true).await.unwrap();
    settle().await;
    assert_eq!(cmds.try_recv().ok(), Some(SleepCmd::Release));
    assert_eq!(at_once(&drain(&mut rx).await), vec![true]);
}

#[spectra_core::rt::test(paused)]
async fn at_start_is_at_once_until_unlocked() {
    let (bus, mut rx) = start(cfg("at_start = true"), None);
    let got = drain(&mut rx).await;
    assert_eq!(wanted(&got), vec![true]);
    assert_eq!(at_once(&got), vec![true]);
    let info = got.iter().find_map(|e| e.part::<LockInfo>()).unwrap();
    assert!(info.at_start);
    bus.publish(Event::LockChanged(true));
    assert!(at_once(&drain(&mut rx).await).is_empty());
    bus.publish(Event::LockChanged(false));
    assert_eq!(at_once(&drain(&mut rx).await), vec![false]);
    bus.publish(Event::LockRequest);
    assert_eq!(at_once(&drain(&mut rx).await), Vec::<bool>::new());
}

// A config reload never locks, but the shell still learns `at_start` (its
// own lock at its next start comes from the state cache).
#[spectra_core::rt::test(paused)]
async fn reload_keeps_at_start_in_the_info_without_locking() {
    let mut c = cfg("at_start = true");
    c.first_start = false;
    let (_bus, mut rx) = start(c, None);
    let got = drain(&mut rx).await;
    assert!(wanted(&got).is_empty());
    assert!(at_once(&got).is_empty());
    assert!(
        got.iter()
            .find_map(|e| e.part::<LockInfo>())
            .unwrap()
            .at_start
    );
    let (_bus, mut rx) = start(cfg("at_start = true\nenable = false"), None);
    let got = drain(&mut rx).await;
    assert!(
        !got.iter()
            .find_map(|e| e.part::<LockInfo>())
            .unwrap()
            .at_start
    );
}

// Fail closed across a long sleep (suspend-then-hibernate): a lock that was
// not confirmed in time is still asked for after the wake and a shell
// reconnect (its `locked: false`); a confirmed one is never taken back.
#[spectra_core::rt::test(paused)]
async fn long_sleep_and_reconnect_never_drop_the_lock() {
    let (sleep, sig, mut cmds) = fake_sleep();
    let (bus, mut rx) = start(cfg(""), Some(sleep));
    settle().await;
    sig.send(true).await.unwrap();
    assert!(next_wanted(&mut rx).await);
    spectra_core::rt::time::advance(Duration::from_millis(4000)).await;
    assert_eq!(cmds.recv().await, Some(SleepCmd::Release));
    spectra_core::rt::time::advance(Duration::from_secs(2 * 3600)).await;
    sig.send(false).await.unwrap();
    assert_eq!(cmds.recv().await, Some(SleepCmd::Inhibit));
    bus.publish(Event::LockChanged(false));
    let got = drain(&mut rx).await;
    assert!(wanted(&got).is_empty(), "request kept: {got:?}");
    // Now the shell locks, sleeps again, wakes and reconnects.
    bus.publish(Event::LockChanged(true));
    assert!(!next_wanted(&mut rx).await);
    sig.send(true).await.unwrap();
    assert_eq!(cmds.recv().await, Some(SleepCmd::Release));
    spectra_core::rt::time::advance(Duration::from_secs(2 * 3600)).await;
    sig.send(false).await.unwrap();
    assert_eq!(cmds.recv().await, Some(SleepCmd::Inhibit));
    let got = drain(&mut rx).await;
    assert!(
        wanted(&got).is_empty(),
        "nothing asked of a locked shell: {got:?}"
    );
}

// A finger match this soon after the reader's first prompt (a lock, a wake)
// is dropped: a power-button reader keeps the waking press.
#[test]
fn fingerprint_fresh_ms_key() {
    assert_eq!(cfg("").fingerprint_fresh_ms, 1500);
    assert_eq!(LockInfo::default().fingerprint_fresh_ms, 1500);
    let c = cfg("fingerprint_fresh_ms = 0");
    c.validate().unwrap();
    assert_eq!(
        resolve::lock_info(&c, &[], &Roles::default()).fingerprint_fresh_ms,
        0
    );
    assert!(err("fingerprint_fresh_ms = 10001").contains("fingerprint_fresh_ms"));
}

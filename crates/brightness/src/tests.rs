use super::*;
use spectra_core::model::{BrightnessChange, Monitor, Roles, Snapshot};
use spectra_core::rt::sync::{Notify, broadcast};
use std::io;
use std::sync::Mutex;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::Duration;

const DETECT: &str = "\
Display 1
   I2C bus:  /dev/i2c-4
   DRM connector:           card1-DP-1
   EDID synopsis:
      Mfg id:               DEL
   VCP version:         2.1

Invalid display
   I2C bus:  /dev/i2c-5
   DRM connector:           card1-HDMI-A-1
   EDID synopsis:
      Mfg id:               XXX

Display 2
   I2C bus:  /dev/i2c-6
   DRM_connector:           card1-DP-3
   Monitor:                 GSM:LG ULTRAGEAR:
";

// ---- parsers ----

#[test]
fn parse_ddcutil_blocks() {
    let (found, skipped) = detect::parse_ddcutil(DETECT);
    assert_eq!(
        found,
        vec![("DP-1".to_string(), 4), ("DP-3".to_string(), 6)]
    );
    assert!(skipped.is_empty());
    assert!(detect::parse_ddcutil("No displays found.\n").0.is_empty());
    // A block without a connector can't be mapped to a monitor: reported.
    let (found, skipped) = detect::parse_ddcutil("Display 1\n   I2C bus:  /dev/i2c-4\n");
    assert!(found.is_empty());
    assert_eq!(skipped, vec![4]);
    // A malformed connector counts as none; a block without a bus isn't reported.
    let (found, skipped) = detect::parse_ddcutil(
        "Display 1\n   I2C bus:  /dev/i2c-7\n   DRM connector: junk\nDisplay 2\n   DRM connector: card1-DP-2\n",
    );
    assert!(found.is_empty());
    assert_eq!(skipped, vec![7]);
}

#[test]
fn parse_getvcp_brief() {
    assert_eq!(detect::parse_getvcp("VCP 10 C 30 100\n"), Some((30, 100)));
    assert_eq!(detect::parse_getvcp("VCP 10 ERR\n"), None);
    assert_eq!(detect::parse_getvcp(""), None);
}

#[test]
fn parse_brightnessctl_m() {
    let out =
        "intel_backlight,backlight,12000,50%,24000\nbroken line\nacpi_video0,backlight,5,50%,10\n";
    assert_eq!(
        detect::parse_brightnessctl(out),
        vec![
            ("intel_backlight".to_string(), 12000, 24000),
            ("acpi_video0".to_string(), 5, 10)
        ]
    );
}

// ---- config ----

fn cfg(t: &str) -> Config {
    toml::from_str(t).unwrap()
}

#[test]
fn config_defaults_and_validate() {
    let c = cfg("");
    assert!(c.enable);
    assert_eq!(c.step_percent, 5);
    assert!(c.ignore.is_empty());
    c.validate().unwrap();
    assert!(toml::from_str::<Config>("steps = 3").is_err());
    cfg("step_percent = 50\nignore = [\"DP-3\", \"desc:LG\", \"main\"]")
        .validate()
        .unwrap();
    let cases: &[(&str, &str)] = &[
        ("step_percent = 0", "brightness: step_percent"),
        ("step_percent = 51", "brightness: step_percent"),
        ("ignore = [\"\"]", "brightness: ignore"),
        ("ignore = [\"desc:\"]", "brightness: ignore"),
    ];
    for (t, want) in cases {
        let e = format!("{:#}", cfg(t).validate().unwrap_err());
        assert!(e.starts_with(want), "{t:?} -> {e:?}, want prefix {want:?}");
    }
}

// ---- fake runner ----

type Calls = Arc<Mutex<Vec<Vec<String>>>>;

fn fake<F>(handler: F) -> (Runner, Calls)
where
    F: Fn(&[String]) -> BoxFuture<'static, io::Result<String>> + Send + Sync + 'static,
{
    let calls: Calls = Arc::default();
    let c = calls.clone();
    let runner: Runner = Arc::new(move |argv: Vec<String>| {
        c.lock().unwrap().push(argv.clone());
        handler(&argv)
    });
    (runner, calls)
}

fn ok(s: &str) -> BoxFuture<'static, io::Result<String>> {
    let s = s.to_string();
    Box::pin(async move { Ok(s) })
}

fn not_found() -> BoxFuture<'static, io::Result<String>> {
    Box::pin(async { Err(io::Error::from(io::ErrorKind::NotFound)) })
}

/// DP-1 on bus 4 at 30/100, DP-3 on bus 6 at 160/200 (80 %), no
/// brightnessctl. Writes succeed at once.
fn standard(argv: &[String]) -> BoxFuture<'static, io::Result<String>> {
    let a: Vec<&str> = argv.iter().map(String::as_str).collect();
    match a.as_slice() {
        ["ddcutil", "detect", "--brief"] => ok(DETECT),
        ["ddcutil", "--bus", "4", "getvcp", "10", "--brief"] => ok("VCP 10 C 30 100\n"),
        ["ddcutil", "--bus", "6", "getvcp", "10", "--brief"] => ok("VCP 10 C 160 200\n"),
        ["ddcutil", "--bus", _, "setvcp", "10", _] => ok(""),
        ["brightnessctl", ..] => not_found(),
        _ => panic!("unexpected argv {argv:?}"),
    }
}

fn writes(calls: &Calls) -> Vec<Vec<String>> {
    calls
        .lock()
        .unwrap()
        .iter()
        .filter(|a| a.iter().any(|s| s == "setvcp" || s == "set"))
        .cloned()
        .collect()
}

fn argv(s: &str) -> Vec<String> {
    s.split(' ').map(String::from).collect()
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

fn snap(names: &[&str]) -> Snapshot {
    Snapshot {
        monitors: names.iter().map(|n| mon(n)).collect(),
        windows: vec![],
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

fn map(entries: &[(&str, u8)]) -> BrightnessMap {
    entries.iter().map(|(k, v)| (k.to_string(), *v)).collect()
}

async fn drain(rx: &mut broadcast::Receiver<Event>) -> Vec<BrightnessMap> {
    let mut out = Vec::new();
    while let Ok(Ok(ev)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        if let Some(m) = ev.part::<BrightnessMap>() {
            out.push((*m).clone());
        }
    }
    out
}

fn start(c: Config, runner: Runner) -> (Bus, broadcast::Receiver<Event>) {
    let bus = Bus::new();
    let rx = bus.subscribe();
    spectra_core::rt::spawn(run(bus.clone(), c, runner));
    (bus, rx)
}

/// Starts the module with DP-1 and DP-3 present and returns after the
/// first detection was published.
async fn started(
    c: Config,
    runner: Runner,
) -> (Bus, broadcast::Receiver<Event>, Vec<BrightnessMap>) {
    let (bus, mut rx) = start(c, runner);
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "DP-3"])));
    bus.publish(Event::RolesChanged(roles()));
    let got = drain(&mut rx).await;
    (bus, rx, got)
}

fn set(bus: &Bus, monitor: Option<&str>, change: BrightnessChange) {
    bus.publish(Event::BrightnessSet {
        monitor: monitor.map(String::from),
        change,
    });
}

// ---- module ----

#[spectra_core::rt::test(paused)]
async fn detects_and_publishes() {
    let (runner, _) = fake(standard);
    let (_bus, _rx, got) = started(cfg(""), runner).await;
    assert_eq!(got.first(), Some(&map(&[])));
    assert_eq!(got.last(), Some(&map(&[("DP-1", 30), ("DP-3", 80)])));
}

#[spectra_core::rt::test(paused)]
async fn ignore_hides_monitor() {
    let (runner, calls) = fake(standard);
    let (bus, mut rx, got) = started(cfg("ignore = [\"DP-3\"]"), runner).await;
    assert!(got.iter().all(|m| !m.contains_key("DP-3")), "{got:?}");
    assert_eq!(got.last(), Some(&map(&[("DP-1", 30)])));
    // Not even read.
    assert!(
        !calls
            .lock()
            .unwrap()
            .iter()
            .any(|a| a.contains(&"6".to_string()))
    );
    // A request for it is dropped.
    set(&bus, Some("DP-3"), BrightnessChange::Value(10));
    assert!(drain(&mut rx).await.is_empty());
    assert!(writes(&calls).is_empty());
}

#[spectra_core::rt::test(paused)]
async fn ignore_by_role_waits_for_roles() {
    let (runner, _) = fake(standard);
    let (bus, mut rx) = start(cfg("ignore = [\"comms\"]"), runner);
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "DP-3"])));
    let got = drain(&mut rx).await;
    assert!(got.iter().all(|m| !m.contains_key("DP-3")), "{got:?}");
    bus.publish(Event::RolesChanged(roles()));
    let got = drain(&mut rx).await;
    assert_eq!(got.last(), Some(&map(&[("DP-1", 30)])));
}

#[spectra_core::rt::test(paused)]
async fn set_value_writes_scaled() {
    let (runner, calls) = fake(standard);
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    set(&bus, Some("DP-3"), BrightnessChange::Value(50));
    assert_eq!(
        drain(&mut rx).await,
        vec![map(&[("DP-1", 30), ("DP-3", 50)])]
    );
    assert_eq!(writes(&calls), vec![argv("ddcutil --bus 6 setvcp 10 100")]);
}

#[spectra_core::rt::test(paused)]
async fn set_resolves_specs_and_all() {
    let (runner, calls) = fake(standard);
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    set(&bus, Some("main"), BrightnessChange::Value(40));
    set(&bus, Some("desc:desc DP-3"), BrightnessChange::Value(60));
    drain(&mut rx).await;
    set(&bus, None, BrightnessChange::Step(-1));
    assert_eq!(
        drain(&mut rx).await,
        vec![map(&[("DP-1", 35), ("DP-3", 55)])]
    );
    // A spec matching no controllable monitor is dropped.
    set(&bus, Some("media"), BrightnessChange::Value(1));
    set(&bus, Some("HDMI-A-9"), BrightnessChange::Value(1));
    assert!(drain(&mut rx).await.is_empty());
    let mut w = writes(&calls);
    w.sort();
    let mut want = vec![
        argv("ddcutil --bus 4 setvcp 10 40"),
        argv("ddcutil --bus 6 setvcp 10 120"),
        argv("ddcutil --bus 4 setvcp 10 35"),
        argv("ddcutil --bus 6 setvcp 10 110"),
    ];
    want.sort();
    assert_eq!(w, want);
}

#[spectra_core::rt::test(paused)]
async fn step_clamps() {
    let (runner, calls) = fake(|a: &[String]| {
        if a.iter().any(|s| s == "getvcp") && a[2] == "4" {
            ok("VCP 10 C 98 100\n")
        } else {
            standard(a)
        }
    });
    let (bus, mut rx, got) = started(cfg(""), runner).await;
    assert_eq!(got.last().unwrap()["DP-1"], 98);
    set(&bus, Some("DP-1"), BrightnessChange::Step(1));
    assert_eq!(drain(&mut rx).await.last().unwrap()["DP-1"], 100);
    // Huge steps saturate instead of overflowing.
    set(&bus, Some("DP-1"), BrightnessChange::Step(i32::MIN));
    assert_eq!(drain(&mut rx).await.last().unwrap()["DP-1"], 0);
    set(&bus, Some("DP-1"), BrightnessChange::Step(i32::MAX));
    assert_eq!(drain(&mut rx).await.last().unwrap()["DP-1"], 100);
    let w = writes(&calls);
    assert_eq!(w.first(), Some(&argv("ddcutil --bus 4 setvcp 10 100")));
}

#[spectra_core::rt::test(paused)]
async fn write_coalesces_while_busy() {
    let gate = Arc::new(Notify::new());
    let n = Arc::new(AtomicUsize::new(0));
    let (g, n2) = (gate.clone(), n.clone());
    let (runner, calls) = fake(move |a: &[String]| {
        if a.iter().any(|s| s == "setvcp") && n2.fetch_add(1, Ordering::SeqCst) == 0 {
            let g = g.clone();
            Box::pin(async move {
                g.notified().await;
                Ok(String::new())
            })
        } else {
            standard(a)
        }
    });
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    set(&bus, Some("DP-1"), BrightnessChange::Value(5));
    drain(&mut rx).await;
    for v in [10, 20, 30] {
        set(&bus, Some("DP-1"), BrightnessChange::Value(v));
    }
    // The loop isn't blocked: each value is published at once.
    let got = drain(&mut rx).await;
    assert_eq!(got.len(), 3);
    assert_eq!(got.last().unwrap()["DP-1"], 30);
    assert_eq!(writes(&calls), vec![argv("ddcutil --bus 4 setvcp 10 5")]);
    gate.notify_one();
    drain(&mut rx).await;
    assert_eq!(
        writes(&calls),
        vec![
            argv("ddcutil --bus 4 setvcp 10 5"),
            argv("ddcutil --bus 4 setvcp 10 30")
        ]
    );
}

#[spectra_core::rt::test(paused)]
async fn hung_write_times_out() {
    let n = Arc::new(AtomicUsize::new(0));
    let n2 = n.clone();
    let (runner, calls) = fake(move |a: &[String]| {
        if a.iter().any(|s| s == "setvcp") && n2.fetch_add(1, Ordering::SeqCst) == 0 {
            Box::pin(std::future::pending())
        } else {
            standard(a)
        }
    });
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    set(&bus, Some("DP-1"), BrightnessChange::Value(10));
    drain(&mut rx).await;
    set(&bus, Some("DP-1"), BrightnessChange::Value(20));
    drain(&mut rx).await;
    spectra_core::rt::time::sleep(Duration::from_millis(4500)).await;
    assert_eq!(writes(&calls).len(), 1);
    spectra_core::rt::time::sleep(Duration::from_millis(1000)).await;
    assert_eq!(
        writes(&calls),
        vec![
            argv("ddcutil --bus 4 setvcp 10 10"),
            argv("ddcutil --bus 4 setvcp 10 20")
        ]
    );
}

#[spectra_core::rt::test(paused)]
async fn hung_detect_times_out() {
    let (runner, _) = fake(|a: &[String]| {
        if a.iter().any(|s| s == "detect") {
            Box::pin(std::future::pending())
        } else {
            standard(a)
        }
    });
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    spectra_core::rt::time::sleep(Duration::from_secs(21)).await;
    // Still responsive; nothing controllable, so the request is dropped.
    set(&bus, None, BrightnessChange::Value(10));
    assert!(drain(&mut rx).await.is_empty());
}

#[spectra_core::rt::test(paused)]
async fn redetect_on_monitor_change() {
    let (runner, calls) = fake(standard);
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    let detects = || {
        calls
            .lock()
            .unwrap()
            .iter()
            .filter(|a| a.contains(&"detect".to_string()))
            .count()
    };
    let before = detects();
    // Same names: no re-detection.
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "DP-3"])));
    assert!(drain(&mut rx).await.is_empty());
    assert_eq!(detects(), before);
    bus.publish(Event::WindowsChanged(snap(&["DP-1"])));
    let got = drain(&mut rx).await;
    assert_eq!(got.last(), Some(&map(&[("DP-1", 30)])));
    assert_eq!(detects(), before + 1);
    set(&bus, Some("DP-3"), BrightnessChange::Value(10));
    assert!(drain(&mut rx).await.is_empty());
}

#[spectra_core::rt::test(paused)]
async fn missing_ddcutil_is_quiet() {
    let (runner, calls) = fake(|a: &[String]| {
        if a[0] == "ddcutil" {
            not_found()
        } else {
            standard(a)
        }
    });
    let (bus, mut rx, got) = started(cfg(""), runner).await;
    assert!(got.iter().all(BrightnessMap::is_empty), "{got:?}");
    set(&bus, None, BrightnessChange::Step(1));
    assert!(drain(&mut rx).await.is_empty());
    assert!(writes(&calls).is_empty());
}

#[spectra_core::rt::test(paused)]
async fn backlight_goes_to_internal_panel() {
    let (runner, calls) = fake(|a: &[String]| {
        let a: Vec<&str> = a.iter().map(String::as_str).collect();
        match a.as_slice() {
            ["ddcutil", ..] => not_found(),
            ["brightnessctl", "-m", "--class=backlight"] => {
                ok("intel_backlight,backlight,12000,50%,24000\nother,backlight,1,100%,1\n")
            }
            ["brightnessctl", "-d", "intel_backlight", "set", _] => ok(""),
            _ => panic!("unexpected argv {a:?}"),
        }
    });
    let (bus, mut rx) = start(cfg(""), runner);
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "eDP-1"])));
    bus.publish(Event::RolesChanged(Roles::default()));
    let got = drain(&mut rx).await;
    assert_eq!(got.last(), Some(&map(&[("eDP-1", 50)])));
    set(&bus, Some("eDP-1"), BrightnessChange::Value(75));
    drain(&mut rx).await;
    assert_eq!(
        writes(&calls),
        vec![argv("brightnessctl -d intel_backlight set 75%")]
    );
}

#[spectra_core::rt::test(paused)]
async fn disabled_publishes_empty_and_ignores() {
    let (runner, calls) = fake(standard);
    let (bus, mut rx, got) = started(cfg("enable = false"), runner).await;
    assert_eq!(got, vec![map(&[])]);
    set(&bus, None, BrightnessChange::Value(10));
    assert!(drain(&mut rx).await.is_empty());
    assert!(calls.lock().unwrap().is_empty());
}

fn detects(calls: &Calls) -> usize {
    calls
        .lock()
        .unwrap()
        .iter()
        .filter(|a| a.contains(&"detect".to_string()))
        .count()
}

/// DETECT without the DP-3 block.
fn detect_dp1_only() -> String {
    DETECT.split("Display 2").next().unwrap().to_string()
}

#[spectra_core::rt::test(paused)]
async fn failed_read_keeps_previous_entry() {
    let reads = Arc::new(AtomicUsize::new(0));
    let r = reads.clone();
    let (runner, calls) = fake(move |a: &[String]| {
        let bus6_read = a.iter().any(|s| s == "getvcp") && a[2] == "6";
        if bus6_read && r.fetch_add(1, Ordering::SeqCst) > 0 {
            Box::pin(async { Err(io::Error::other("DDC communication failed")) })
        } else {
            standard(a)
        }
    });
    let (bus, mut rx, got) = started(cfg(""), runner).await;
    assert_eq!(got.last(), Some(&map(&[("DP-1", 30), ("DP-3", 80)])));
    // A hotplug elsewhere re-detects; DP-3's read fails this time.
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "DP-3", "HDMI-A-1"])));
    let got = drain(&mut rx).await;
    assert!(got.iter().all(|m| m.get("DP-3") == Some(&80)), "{got:?}");
    assert!(reads.load(Ordering::SeqCst) >= 2);
    // Its worker still writes.
    set(&bus, Some("DP-3"), BrightnessChange::Value(50));
    assert_eq!(
        drain(&mut rx).await.last(),
        Some(&map(&[("DP-1", 30), ("DP-3", 50)]))
    );
    assert_eq!(writes(&calls), vec![argv("ddcutil --bus 6 setvcp 10 100")]);
}

#[spectra_core::rt::test(paused)]
async fn missing_monitor_redetects_once() {
    // First detect lacks DP-3, the retry finds it.
    let n = Arc::new(AtomicUsize::new(0));
    let n2 = n.clone();
    let (runner, calls) = fake(move |a: &[String]| {
        if a.iter().any(|s| s == "detect") && n2.fetch_add(1, Ordering::SeqCst) == 0 {
            ok(&detect_dp1_only())
        } else {
            standard(a)
        }
    });
    let (_bus, mut rx, got) = started(cfg(""), runner).await;
    assert_eq!(got.last(), Some(&map(&[("DP-1", 30)])));
    assert_eq!(detects(&calls), 1);
    spectra_core::rt::time::sleep(Duration::from_millis(2000)).await;
    assert_eq!(detects(&calls), 1);
    spectra_core::rt::time::sleep(Duration::from_millis(600)).await;
    assert_eq!(detects(&calls), 2);
    assert_eq!(
        drain(&mut rx).await.last(),
        Some(&map(&[("DP-1", 30), ("DP-3", 80)]))
    );
    spectra_core::rt::time::sleep(Duration::from_secs(30)).await;
    assert_eq!(detects(&calls), 2);

    // DP-3 never shows up: still exactly one retry.
    let (runner, calls) = fake(|a: &[String]| {
        if a.iter().any(|s| s == "detect") {
            ok(&detect_dp1_only())
        } else {
            standard(a)
        }
    });
    let (_bus, _rx, _) = started(cfg(""), runner).await;
    spectra_core::rt::time::sleep(Duration::from_secs(30)).await;
    assert_eq!(detects(&calls), 2);
}

#[spectra_core::rt::test(paused)]
async fn removed_monitor_worker_stops() {
    let n = Arc::new(AtomicUsize::new(0));
    let n2 = n.clone();
    let (runner, calls) = fake(move |a: &[String]| {
        if a.iter().any(|s| s == "setvcp") && n2.fetch_add(1, Ordering::SeqCst) == 0 {
            Box::pin(std::future::pending())
        } else {
            standard(a)
        }
    });
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    set(&bus, Some("DP-1"), BrightnessChange::Value(10));
    drain(&mut rx).await;
    set(&bus, Some("DP-1"), BrightnessChange::Value(20));
    drain(&mut rx).await;
    bus.publish(Event::WindowsChanged(snap(&["DP-3"])));
    drain(&mut rx).await;
    spectra_core::rt::time::sleep(Duration::from_secs(30)).await;
    assert_eq!(writes(&calls), vec![argv("ddcutil --bus 4 setvcp 10 10")]);
}

#[spectra_core::rt::test(paused)]
async fn optimistic_value_survives_redetect() {
    // The second detect blocks until released and then reports DP-1 on a
    // new bus (7).
    let gate = Arc::new(Notify::new());
    let n = Arc::new(AtomicUsize::new(0));
    let (g, n2) = (gate.clone(), n.clone());
    let (runner, calls) = fake(move |a: &[String]| {
        let v: Vec<&str> = a.iter().map(String::as_str).collect();
        match v.as_slice() {
            ["ddcutil", "detect", "--brief"] if n2.fetch_add(1, Ordering::SeqCst) == 1 => {
                let g = g.clone();
                Box::pin(async move {
                    g.notified().await;
                    Ok(DETECT.replace("/dev/i2c-4", "/dev/i2c-7"))
                })
            }
            ["ddcutil", "--bus", "7", "getvcp", "10", "--brief"] => ok("VCP 10 C 30 100\n"),
            _ => standard(a),
        }
    });
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "DP-3", "HDMI-A-1"])));
    drain(&mut rx).await;
    set(&bus, Some("DP-1"), BrightnessChange::Value(55));
    drain(&mut rx).await;
    gate.notify_one();
    let got = drain(&mut rx).await;
    assert!(got.iter().all(|m| m["DP-1"] == 55), "{got:?}");
    assert_eq!(
        writes(&calls),
        vec![
            argv("ddcutil --bus 4 setvcp 10 55"),
            argv("ddcutil --bus 7 setvcp 10 55")
        ]
    );
}

#[spectra_core::rt::test(paused)]
async fn stale_detection_dropped() {
    // The second detect (for the first change) hangs until released and
    // would report DP-3; the third (for the newer change) answers at once.
    let gate = Arc::new(Notify::new());
    let n = Arc::new(AtomicUsize::new(0));
    let (g, n2) = (gate.clone(), n.clone());
    let (runner, _) = fake(move |a: &[String]| {
        if a.iter().any(|s| s == "detect") && n2.fetch_add(1, Ordering::SeqCst) == 1 {
            let g = g.clone();
            Box::pin(async move {
                g.notified().await;
                Ok(DETECT.to_string())
            })
        } else {
            standard(a)
        }
    });
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "DP-3", "HDMI-A-1"])));
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "HDMI-A-1"])));
    drain(&mut rx).await;
    gate.notify_one();
    let got = drain(&mut rx).await;
    assert!(got.iter().all(|m| !m.contains_key("DP-3")), "{got:?}");
    spectra_core::rt::time::sleep(Duration::from_secs(10)).await;
    assert!(drain(&mut rx).await.iter().all(|m| !m.contains_key("DP-3")));
}

#[spectra_core::rt::test(paused)]
async fn slow_detect_gets_its_own_timeout() {
    // 10 s is over the 5 s command limit but within the detect limit.
    let (runner, _) = fake(|a: &[String]| {
        if a.iter().any(|s| s == "detect") {
            Box::pin(async {
                spectra_core::rt::time::sleep(Duration::from_secs(10)).await;
                Ok(DETECT.to_string())
            })
        } else {
            standard(a)
        }
    });
    let (bus, mut rx) = start(cfg(""), runner);
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "DP-3"])));
    bus.publish(Event::RolesChanged(roles()));
    spectra_core::rt::time::sleep(Duration::from_secs(12)).await;
    let got = drain(&mut rx).await;
    assert_eq!(got.last(), Some(&map(&[("DP-1", 30), ("DP-3", 80)])));
}

#[spectra_core::rt::test(paused)]
async fn dim_lowers_only_the_panel_and_restores_it() {
    let (runner, calls) = fake(|a: &[String]| {
        let a: Vec<&str> = a.iter().map(String::as_str).collect();
        match a.as_slice() {
            ["ddcutil", "detect", "--brief"] => ok(DETECT),
            ["ddcutil", "--bus", "4", "getvcp", "10", "--brief"] => ok("VCP 10 C 30 100\n"),
            ["ddcutil", "--bus", "6", "getvcp", "10", "--brief"] => ok("VCP 10 C 160 200\n"),
            ["brightnessctl", "-m", "--class=backlight"] => {
                ok("intel_backlight,backlight,12000,50%,24000\n")
            }
            ["brightnessctl", "-d", "intel_backlight", "set", _] => ok(""),
            _ => panic!("unexpected argv {a:?}"),
        }
    });
    let (bus, mut rx) = start(cfg(""), runner);
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "eDP-1"])));
    bus.publish(Event::RolesChanged(Roles::default()));
    drain(&mut rx).await;
    bus.publish(Event::Dim(Some(30)));
    // The dim is not a brightness change: the OSD stays quiet.
    assert!(drain(&mut rx).await.is_empty());
    bus.publish(Event::Dim(None));
    drain(&mut rx).await;
    assert_eq!(
        writes(&calls),
        vec![
            argv("brightnessctl -d intel_backlight set 15%"),
            argv("brightnessctl -d intel_backlight set 50%"),
        ]
    );
}

mod level;
mod lights;
mod node;

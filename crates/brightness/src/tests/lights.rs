//! The laptop's lights: sysfs, logind, the keys, the keyboard.

use super::*;
use crate::backlight::Setter;
use spectra_core::model::KbdBacklight;
use spectra_core::protocol::ClientMsg;

type Sets = Arc<Mutex<Vec<(String, String, u32)>>>;

fn setter() -> (Setter, Sets) {
    let sets: Sets = Arc::default();
    let s = sets.clone();
    let f: Setter = Arc::new(move |class, dev, v| {
        s.lock().unwrap().push((class.to_string(), dev, v));
        Box::pin(async { Ok(()) })
    });
    (f, sets)
}

fn light(root: &std::path::Path, class: &str, dev: &str, cur: u32, max: u32) {
    let d = root.join("class").join(class).join(dev);
    std::fs::create_dir_all(&d).unwrap();
    std::fs::write(d.join("brightness"), format!("{cur}\n")).unwrap();
    std::fs::write(d.join("max_brightness"), format!("{max}\n")).unwrap();
    if class == "backlight" {
        std::fs::write(d.join("actual_brightness"), format!("{cur}\n")).unwrap();
    }
}

fn no_ddc(a: &[String]) -> BoxFuture<'static, io::Result<String>> {
    match a.first().map(String::as_str) {
        Some("ddcutil") => not_found(),
        _ => panic!("unexpected argv {a:?}"),
    }
}

fn client(bus: &Bus, m: ClientMsg) {
    bus.publish(Event::Client(m));
}

#[spectra_core::rt::test]
async fn the_panel_through_sysfs_and_logind_follows_other_tools() {
    let t = tempfile::tempdir().unwrap();
    light(t.path(), "backlight", "intel_backlight", 12000, 24000);
    let (runner, calls) = fake(no_ddc);
    let (set_fn, sets) = setter();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let io = Io {
        runner,
        sysfs: Some(t.path().to_path_buf()),
        setter: Some(set_fn),
    };
    spectra_core::rt::spawn(run_with(bus.clone(), cfg("keys = \"panel\""), io));
    bus.publish(Event::WindowsChanged(snap(&["DP-1", "eDP-1"])));
    bus.publish(Event::RolesChanged(Roles::default()));
    assert_eq!(drain(&mut rx).await.last(), Some(&map(&[("eDP-1", 50)])));

    // keys = "panel": the panel, whichever monitor is focused.
    client(
        &bus,
        ClientMsg::BrightnessKey {
            focused: Some("DP-1".into()),
            step: 1,
        },
    );
    assert_eq!(drain(&mut rx).await.last(), Some(&map(&[("eDP-1", 55)])));
    assert_eq!(
        sets.lock().unwrap().as_slice(),
        [(
            "backlight".to_string(),
            "intel_backlight".to_string(),
            13200
        )]
    );
    assert!(writes(&calls).is_empty(), "no brightnessctl");

    // Another tool writes the backlight: the state follows.
    let d = t.path().join("class/backlight/intel_backlight");
    std::fs::write(d.join("actual_brightness"), "6000\n").unwrap();
    std::fs::write(d.join("brightness"), "6000\n").unwrap();
    assert_eq!(drain(&mut rx).await.last(), Some(&map(&[("eDP-1", 25)])));
}

#[spectra_core::rt::test(paused)]
async fn keys_follow_the_focused_monitor_or_all() {
    let (runner, _) = fake(standard);
    let (bus, mut rx, _) = started(cfg(""), runner).await;
    client(
        &bus,
        ClientMsg::BrightnessKey {
            focused: Some("DP-3".into()),
            step: -1,
        },
    );
    assert_eq!(
        drain(&mut rx).await.last(),
        Some(&map(&[("DP-1", 30), ("DP-3", 75)]))
    );
    // No focused monitor known: nothing, not every screen.
    client(
        &bus,
        ClientMsg::BrightnessKey {
            focused: None,
            step: 1,
        },
    );
    assert!(drain(&mut rx).await.is_empty());

    let (runner, _) = fake(standard);
    let (bus, mut rx, _) = started(cfg("keys = \"all\""), runner).await;
    client(
        &bus,
        ClientMsg::BrightnessKey {
            focused: Some("DP-3".into()),
            step: 1,
        },
    );
    assert_eq!(
        drain(&mut rx).await.last(),
        Some(&map(&[("DP-1", 35), ("DP-3", 85)]))
    );
}

#[spectra_core::rt::test]
async fn the_keyboard_steps_within_its_levels() {
    let t = tempfile::tempdir().unwrap();
    light(t.path(), "leds", "tpacpi::kbd_backlight", 1, 2);
    let (runner, _) = fake(no_ddc);
    let (set_fn, sets) = setter();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let io = Io {
        runner,
        sysfs: Some(t.path().to_path_buf()),
        setter: Some(set_fn),
    };
    spectra_core::rt::spawn(run_with(bus.clone(), cfg(""), io));
    let kbd = |evs: &[Event]| -> Vec<KbdBacklight> {
        evs.iter()
            .filter_map(|e| e.part::<KbdBacklight>().cloned())
            .collect()
    };
    let mut all = Vec::new();
    while let Ok(Ok(e)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        all.push(e);
    }
    assert_eq!(kbd(&all).last(), Some(&KbdBacklight { level: 1, max: 2 }));
    for _ in 0..2 {
        client(
            &bus,
            ClientMsg::KbdBrightness {
                value: None,
                step: Some(1),
            },
        );
    }
    let mut all = Vec::new();
    while let Ok(Ok(e)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        all.push(e);
    }
    assert_eq!(kbd(&all), [KbdBacklight { level: 2, max: 2 }]);
    assert_eq!(
        sets.lock().unwrap().last(),
        Some(&("leds".to_string(), "tpacpi::kbd_backlight".to_string(), 2))
    );
}

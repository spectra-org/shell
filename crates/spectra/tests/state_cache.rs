//! The state cache: what the shell shows before the daemon answers.

use std::time::Duration;

use spectra::state_cache;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{BarInfo, Fit, Notif, WallpaperMap, WallpaperView};

fn wallpaper(path: &str) -> Event {
    let mut m = WallpaperMap::new();
    m.insert(
        "DP-1".into(),
        WallpaperView {
            path: Some(path.into()),
            fit: Fit::default(),
        },
    );
    Event::slice(m)
}

fn defaults() -> Event {
    spectra::features::defaults(&spectra::features::list(Default::default()).unwrap())
}

fn popup() -> Notif {
    serde_json::from_value(serde_json::json!({
        "id": 1, "app": "a", "summary": "secret", "body": "", "icon": "", "image": null,
        "urgency": "normal", "actions": [], "time": 0
    }))
    .unwrap()
}

fn read(path: &std::path::Path) -> Option<serde_json::Value> {
    let text = std::fs::read_to_string(path).ok()?;
    Some(serde_json::from_str(&text).unwrap())
}

async fn settle() {
    spectra_core::rt::time::sleep(state_cache::DEBOUNCE + Duration::from_millis(50)).await;
}

#[spectra_core::rt::test(paused)]
async fn written_once_wallpaper_and_bar_are_known() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("spectra/state-cache.json");
    let bus = Bus::new();
    spectra_core::rt::spawn(state_cache::run(bus.clone(), path.clone()));
    bus.publish(defaults());
    bus.publish(Event::slice(BarInfo::default()));
    settle().await;
    assert!(read(&path).is_none(), "not before the wallpaper is known");
    bus.publish(wallpaper("/w/a.jpg"));
    settle().await;
    let v = read(&path).expect("written");
    assert_eq!(v["version"], 1);
    assert_eq!(v["wallpaper"]["DP-1"]["path"], "/w/a.jpg");
    assert_eq!(v["bar"]["default"]["position"], "left");
    assert!(!dir.path().join("spectra/state-cache.json.tmp").exists());
}

#[spectra_core::rt::test(paused)]
async fn follows_changes() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("state-cache.json");
    let bus = Bus::new();
    spectra_core::rt::spawn(state_cache::run(bus.clone(), path.clone()));
    bus.publish(defaults());
    bus.publish(Event::slice(BarInfo::default()));
    bus.publish(wallpaper("/w/a.jpg"));
    settle().await;
    bus.publish(wallpaper("/w/b.jpg"));
    settle().await;
    assert_eq!(
        read(&path).unwrap()["wallpaper"]["DP-1"]["path"],
        "/w/b.jpg"
    );
}

#[spectra_core::rt::test(paused)]
async fn keeps_only_the_look() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("state-cache.json");
    let bus = Bus::new();
    spectra_core::rt::spawn(state_cache::run(bus.clone(), path.clone()));
    bus.publish(defaults());
    bus.publish(Event::slice(vec![popup()]));
    bus.publish(Event::slice(spectra_core::model::LockRequest(true)));
    bus.publish(Event::slice(BarInfo::default()));
    bus.publish(wallpaper("/w/a.jpg"));
    settle().await;
    let v = read(&path).unwrap();
    let mut keys: Vec<_> = v.as_object().unwrap().keys().cloned().collect();
    keys.sort();
    assert_eq!(
        keys,
        [
            "bar",
            "dock",
            "lock",
            "look",
            "media",
            "roles",
            "theme",
            "version",
            "wallpaper",
            "weather"
        ]
    );
    assert!(!v.to_string().contains("secret"));
}

// The lock's config (with `at_start`) is there, so the shell can lock at
// its start before the daemon answers; the request is not.
#[spectra_core::rt::test(paused)]
async fn keeps_the_lock_config() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("state-cache.json");
    let bus = Bus::new();
    spectra_core::rt::spawn(state_cache::run(bus.clone(), path.clone()));
    bus.publish(defaults());
    bus.publish(Event::slice(spectra_core::model::LockInfo {
        at_start: true,
        ..Default::default()
    }));
    bus.publish(Event::slice(spectra_core::model::LockAtOnce(true)));
    bus.publish(Event::slice(BarInfo::default()));
    bus.publish(wallpaper("/w/a.jpg"));
    settle().await;
    let v = read(&path).unwrap();
    assert_eq!(v["lock"]["at_start"], true);
    assert!(v.get("lock_at_once").is_none());
}

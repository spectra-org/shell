//! `theme.mode` (136): a mode's light or dark over `[theme] mode`.

use super::*;
use spectra_core::model::{Fit, WallpaperMap, WallpaperView};

#[spectra_core::rt::test]
async fn a_held_mode_overrides_the_wallpapers_brightness() {
    let d = tempfile::tempdir().unwrap();
    let night = d.path().join("night.png");
    image::RgbImage::from_pixel(160, 90, image::Rgb([0x0b, 0x2a, 0x4c]))
        .save(&night)
        .unwrap();
    let f = d.path().join("spectra/theme.json");
    let bus = Bus::new();
    let task = run(
        bus.clone(),
        theme("source = \"wallpaper\""),
        LookConfig::default(),
        files(&f),
    );
    // Sent before the task first runs, as the engine may at the daemon's
    // start: subscribed at the call, so it is not missed.
    bus.publish(Event::settings(
        "theme",
        [("hold", false.into()), ("mode", "light".into())],
    ));
    let h = spectra_core::rt::spawn(task);
    let mut map = WallpaperMap::new();
    map.insert(
        "DP-1".into(),
        WallpaperView {
            path: Some(night.to_string_lossy().into_owned()),
            fit: Fit::default(),
        },
    );
    spectra_core::rt::time::sleep(std::time::Duration::from_millis(50)).await;
    bus.publish(Event::slice(map));
    let seen = wait_mode(&f, "light").await;
    assert!(seen.contains("\"mode\":\"light\""), "held light: {seen}");
    // The mode ends: `[theme] mode` (auto) again, dark from the picture.
    bus.publish(Event::settings(
        "theme",
        [("hold", false.into()), ("mode", serde_json::Value::Null)],
    ));
    let seen = wait_mode(&f, "dark").await;
    h.abort();
    assert!(seen.contains("\"mode\":\"dark\""), "back to auto: {seen}");
}

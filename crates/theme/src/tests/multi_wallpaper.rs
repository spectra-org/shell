//! `[theme] wallpapers` end to end (122): the module follows every
//! monitor's wallpaper, or only main's.

use std::path::Path;
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Fit, ThemeInfo, WallpaperMap, WallpaperView};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::Receiver;

use crate::{Files, LookConfig, ThemeConfig, run};

fn picture(dir: &Path, name: &str, rgb: [u8; 3]) -> String {
    let p = dir.join(name);
    image::RgbImage::from_fn(160, 90, |x, _| {
        if x < 60 {
            image::Rgb(rgb)
        } else {
            image::Rgb([0x14, 0x14, 0x14])
        }
    })
    .save(&p)
    .unwrap();
    p.to_string_lossy().into_owned()
}

fn map(pics: &[(&str, &str)]) -> Event {
    let m: WallpaperMap = pics
        .iter()
        .map(|(mon, p)| {
            (
                mon.to_string(),
                WallpaperView {
                    path: Some(p.to_string()),
                    fit: Fit::default(),
                },
            )
        })
        .collect();
    Event::slice(m)
}

async fn scheme_from(rx: &mut Receiver<Event>, source: &str) -> Option<Arc<ThemeInfo>> {
    scheme_within(rx, source, 3000).await
}

/// The next wallpaper scheme published with `source`, or None in `ms`.
async fn scheme_within(rx: &mut Receiver<Event>, source: &str, ms: u64) -> Option<Arc<ThemeInfo>> {
    let wait = async {
        loop {
            if let Ok(e) = rx.recv().await
                && let Some(t) = e.part::<ThemeInfo>()
                && t.source.as_deref() == Some(source)
            {
                return Arc::new(t.clone());
            }
        }
    };
    spectra_core::select! {
        t = wait => Some(t),
        _ = spectra_core::rt::time::sleep(Duration::from_millis(ms)) => None,
    }
}

async fn start(cfg: &str, d: &Path) -> (Bus, Receiver<Event>, spectra_core::rt::JoinHandle<()>) {
    let bus = Bus::new();
    let rx = bus.subscribe();
    let cfg: ThemeConfig = toml::from_str(cfg).unwrap();
    let h = spectra_core::rt::spawn({
        let bus = bus.clone();
        let files = Files {
            theme: Some(d.join("spectra/theme.json")),
            seeds: Some(d.join("cache/theme-seeds.json")),
            ..Files::default()
        };
        async move {
            let _ = run(bus, cfg, LookConfig::default(), files).await;
        }
    });
    spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
    (bus, rx, h)
}

#[spectra_core::rt::test]
async fn every_monitor_counts_and_a_side_monitor_recolours() {
    let d = tempfile::tempdir().unwrap();
    let blue = picture(d.path(), "blue.png", [0x70, 0x90, 0xf0]);
    let blue2 = picture(d.path(), "blue2.png", [0x78, 0x98, 0xf0]);
    let red = picture(d.path(), "red.png", [0xf0, 0x70, 0x70]);
    let red2 = picture(d.path(), "red2.png", [0xf0, 0x78, 0x70]);
    let (bus, mut rx, h) = start("source = \"wallpaper\"\nwallpapers = \"all\"", d.path()).await;
    bus.publish(map(&[("DP-1", &blue), ("DP-2", &blue2), ("DP-3", &red)]));
    let first = scheme_from(&mut rx, &blue).await.expect("first scheme");
    // Its pictures' colours are kept for the next merge.
    let hists = std::fs::read_dir(d.path().join("cache/theme-hists")).unwrap();
    assert_eq!(hists.count(), 3);
    // Only side monitors change: still a new scheme, waiting on the new
    // picture; two reds now outvote the main monitor's blue.
    bus.publish(map(&[("DP-1", &blue), ("DP-2", &red2), ("DP-3", &red)]));
    let next = scheme_from(&mut rx, &red2)
        .await
        .expect("side monitor change");
    assert_ne!(first.colours["primary"], next.colours["primary"]);
    // A preview on a side monitor recolours too, and its end goes back.
    bus.publish(Event::Client(ClientMsg::WallpaperPreview {
        path: Some(blue2.clone()),
        monitor: Some("DP-3".into()),
    }));
    let preview = scheme_from(&mut rx, &blue2).await.expect("preview");
    assert_ne!(preview.colours["primary"], next.colours["primary"]);
    bus.publish(Event::Client(ClientMsg::WallpaperPreview {
        path: None,
        monitor: Some("DP-3".into()),
    }));
    // The picture back on screen is the one the colours wait for.
    let back = scheme_from(&mut rx, &red).await.expect("preview end");
    assert_eq!(back.colours["primary"], next.colours["primary"]);
    h.abort();
}

#[spectra_core::rt::test]
async fn main_ignores_the_other_monitors() {
    let d = tempfile::tempdir().unwrap();
    let blue = picture(d.path(), "blue.png", [0x30, 0x50, 0xc0]);
    let red = picture(d.path(), "red.png", [0xc0, 0x30, 0x30]);
    let red2 = picture(d.path(), "red2.png", [0xc8, 0x38, 0x30]);
    let (bus, mut rx, h) = start("source = \"wallpaper\"\nwallpapers = \"main\"", d.path()).await;
    bus.publish(map(&[("DP-1", &blue), ("DP-2", &red)]));
    scheme_from(&mut rx, &blue).await.expect("main's scheme");
    bus.publish(map(&[("DP-1", &blue), ("DP-2", &red2)]));
    assert!(scheme_within(&mut rx, &red2, 500).await.is_none());
    h.abort();
}

#[test]
fn wallpapers_and_weight_keys() {
    use crate::{Wallpapers, Weight};
    let t: ThemeConfig = toml::from_str("").unwrap();
    assert_eq!((t.wallpapers, t.weight), (Wallpapers::Main, Weight::Equal));
    for (s, w) in [
        ("all", Wallpapers::All),
        ("main", Wallpapers::Main),
        ("nudge", Wallpapers::Nudge),
        ("pick", Wallpapers::Pick),
    ] {
        let t: ThemeConfig = toml::from_str(&format!("wallpapers = \"{s}\"")).unwrap();
        assert_eq!(t.wallpapers, w);
    }
    let t: ThemeConfig = toml::from_str("weight = \"area\"").unwrap();
    assert_eq!(t.weight, Weight::Area);
    assert!(toml::from_str::<ThemeConfig>("wallpapers = \"mean\"").is_err());
    assert!(toml::from_str::<ThemeConfig>("weight = \"heavy\"").is_err());
}

mod light_scheme;
mod multi_wallpaper;
mod settings_mode;
mod yaml_scheme;

use super::*;
use spectra_core::bus::Bus;
use spectra_core::bus::Event;
use spectra_core::model::{
    LookFont, LookInfo, LookStyle, PALETTE_ROLES, SHIPPED_SCHEME, ScreenSize, THEME_ROLES,
};
use spectra_core::protocol::ClientMsg;
use std::collections::BTreeMap;
use std::sync::Arc;

fn theme(t: &str) -> ThemeConfig {
    toml::from_str(t).unwrap()
}

fn shipped() -> BTreeMap<String, String> {
    serde_json::from_str(spectra_core::model::SHIPPED_SCHEME_JSON).unwrap()
}

fn write_scheme(dir: &Path, name: &str, colours: &BTreeMap<String, String>) {
    std::fs::write(
        dir.join(format!("{name}.json")),
        serde_json::to_string(colours).unwrap(),
    )
    .unwrap();
}

#[test]
fn defaults() {
    let t = theme("");
    assert_eq!(t.scheme, "catppuccin-macchiato");
    t.validate().unwrap();
    let l: LookConfig = toml::from_str("").unwrap();
    assert_eq!(l.style, LookStyle::Filled);
    assert_eq!(l.font, LookFont::Rubik);
    let l: LookConfig = toml::from_str("style = \"flat\"\nfont = \"geist\"").unwrap();
    assert_eq!((l.style, l.font), (LookStyle::Flat, LookFont::Geist));
}

#[test]
fn unknown_values_and_keys_rejected() {
    assert!(toml::from_str::<LookConfig>("style = \"neon\"").is_err());
    assert!(toml::from_str::<LookConfig>("font = \"comic\"").is_err());
    assert!(toml::from_str::<LookConfig>("fonts = \"rubik\"").is_err());
    assert!(toml::from_str::<ThemeConfig>("schem = \"x\"").is_err());
}

#[test]
fn scheme_name_validated() {
    for bad in ["a/b", "..", "../x", "", "UPPER", "a.b", &"a".repeat(65)] {
        let e = scheme_named(bad).validate().unwrap_err();
        assert!(format!("{e:#}").starts_with("theme: scheme"), "{e:#}");
    }
    for ok in ["x", "my-scheme-2", &"a".repeat(64)] {
        scheme_named(ok).validate().unwrap();
    }
}

fn scheme_named(s: &str) -> ThemeConfig {
    ThemeConfig {
        scheme: s.into(),
        ..ThemeConfig::default()
    }
}

fn files(theme: &Path) -> Files {
    Files {
        theme: Some(theme.to_path_buf()),
        ..Files::default()
    }
}

#[test]
fn wallpaper_keys_and_defaults() {
    let t = theme("");
    assert_eq!(t.source, Source::Scheme);
    assert_eq!(t.variant, VariantChoice::Auto);
    assert_eq!(t.mode, ModeChoice::Auto);
    assert_eq!(t.monitor, "main");
    assert!(t.transition);
    let t = theme(
        "source = \"wallpaper\"\nvariant = \"fruitsalad\"\nmode = \"light\"\nmonitor = \"DP-2\"\ncontrast = 0.5\ntransition = false",
    );
    assert_eq!(
        (
            t.source,
            t.variant,
            t.mode,
            t.monitor.as_str(),
            t.contrast,
            t.transition
        ),
        (
            Source::Wallpaper,
            VariantChoice::FruitSalad,
            ModeChoice::Light,
            "DP-2",
            0.5,
            false
        )
    );
    t.validate().unwrap();
    assert!(toml::from_str::<ThemeConfig>("variant = \"loud\"").is_err());
    assert!(toml::from_str::<ThemeConfig>("source = \"sky\"").is_err());
    assert!(theme("contrast = 1.5").validate().is_err());
    assert!(theme("monitor = \"\"").validate().is_err());
    assert_eq!(
        theme("variant = \"tonalspot\"").variant,
        VariantChoice::TonalSpot
    );
}

#[test]
fn theme_file_has_mode_and_transition() {
    let look = LookInfo {
        style: LookStyle::Filled,
        font: LookFont::Rubik,
        ..LookInfo::default()
    };
    let v: serde_json::Value =
        serde_json::from_str(&theme_file_json(&ThemeInfo::default(), &look, true, None)).unwrap();
    assert_eq!(v["mode"], "dark");
    assert_eq!(v["transition"], true);
    assert_eq!(v["scheme"], "catppuccin-macchiato");
    assert_eq!(v["version"], spectra_theme_file::VERSION);
    assert_eq!(v["style"], "filled");
}

#[test]
fn theme_file_base16_comes_from_the_scheme() {
    let look = LookInfo {
        style: LookStyle::Filled,
        font: LookFont::Rubik,
        ..LookInfo::default()
    };
    let b16 = |info: &ThemeInfo, dir: Option<&std::path::Path>| {
        let t =
            spectra_theme_file::ThemeFile::parse(&theme_file_json(info, &look, true, dir)).unwrap();
        t.base16
    };
    // Shipped: base16-schemes' Catppuccin, flamingo included (what Stylix renders).
    assert_eq!(b16(&ThemeInfo::default(), None)["base0F"], "#f0c6c6");
    // Wallpaper: from the roles.
    let mut wall = ThemeInfo {
        scheme: "wallpaper".into(),
        ..ThemeInfo::default()
    };
    wall.colours.insert("primary".into(), "#123456".into());
    assert_eq!(b16(&wall, None)["base0D"], "#123456");
    // A user scheme's own block wins; without one, the roles.
    let d = tempfile::tempdir().unwrap();
    let mut block = serde_json::Map::new();
    for k in spectra_theme_file::base16::KEYS {
        block.insert(k.into(), "#010203".into());
    }
    let mut file: serde_json::Map<String, serde_json::Value> = ThemeInfo::default()
        .colours
        .into_iter()
        .map(|(k, v)| (k, v.into()))
        .collect();
    std::fs::write(
        d.path().join("plain.json"),
        serde_json::Value::Object(file.clone()).to_string(),
    )
    .unwrap();
    file.insert("base16".into(), block.into());
    std::fs::write(
        d.path().join("mine.json"),
        serde_json::Value::Object(file).to_string(),
    )
    .unwrap();
    let (mine, _) = crate::resolve("mine", Some(d.path()));
    assert_eq!(b16(&mine, Some(d.path()))["base00"], "#010203");
    let (plain, _) = crate::resolve("plain", Some(d.path()));
    assert_eq!(b16(&plain, Some(d.path()))["base0F"], "#f5bde6");
}

#[spectra_core::rt::test]
async fn a_wallpaper_source_keeps_the_last_wallpaper_scheme_at_start() {
    let d = tempfile::tempdir().unwrap();
    let f = d.path().join("spectra/theme.json");
    let mut last = ThemeInfo {
        scheme: "wallpaper".into(),
        ..ThemeInfo::default()
    };
    last.colours.insert("primary".into(), "#123456".into());
    let look = LookInfo {
        style: LookStyle::Filled,
        font: LookFont::Rubik,
        ..LookInfo::default()
    };
    spectra_core::fsutil::write_atomic(&f, &theme_file_json(&last, &look, true, None)).unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let h = spectra_core::rt::spawn(run(
        bus.clone(),
        theme("source = \"wallpaper\""),
        LookConfig::default(),
        files(&f),
    ));
    loop {
        if let Ok(e) = rx.recv().await
            && let Some(t) = e.part::<ThemeInfo>()
        {
            assert_eq!(t.colours["primary"], "#123456");
            break;
        }
    }
    h.abort();
}

#[spectra_core::rt::test]
async fn a_wallpaper_change_writes_its_scheme() {
    use spectra_core::model::{Fit, WallpaperMap, WallpaperView};
    let d = tempfile::tempdir().unwrap();
    let pic = d.path().join("day.png");
    image::RgbImage::from_fn(320, 180, |x, _| {
        let t = x as f32 / 320.0;
        image::Rgb([
            (184.0 + 71.0 * t) as u8,
            (224.0 + 16.0 * t) as u8,
            (255.0 - 79.0 * t) as u8,
        ])
    })
    .save(&pic)
    .unwrap();
    let f = d.path().join("spectra/theme.json");
    let bus = Bus::new();
    let h = spectra_core::rt::spawn(run(
        bus.clone(),
        theme("source = \"wallpaper\""),
        LookConfig::default(),
        Files {
            seeds: Some(d.path().join("seeds.json")),
            ..files(&f)
        },
    ));
    // Let the module subscribe, then show the picture (no monitors known:
    // the first monitor with a picture drives it).
    spectra_core::rt::time::sleep(std::time::Duration::from_millis(50)).await;
    let mut map = WallpaperMap::new();
    map.insert(
        "DP-1".into(),
        WallpaperView {
            path: Some(pic.to_string_lossy().into_owned()),
            fit: Fit::default(),
        },
    );
    bus.publish(Event::slice(map));
    let mut seen = String::new();
    for _ in 0..300 {
        seen = std::fs::read_to_string(&f).unwrap_or_default();
        if seen.contains("\"scheme\":\"wallpaper\"") {
            break;
        }
        spectra_core::rt::time::sleep(std::time::Duration::from_millis(10)).await;
    }
    h.abort();
    assert!(seen.contains("\"scheme\":\"wallpaper\""), "{seen}");
    assert!(seen.contains("\"mode\":\"light\""), "{seen}");
    assert!(d.path().join("seeds.json").exists());
}

/// Waits until theme.json says `mode`, or gives up; returns what it saw.
async fn wait_mode(f: &Path, mode: &str) -> String {
    let want = format!("\"mode\":\"{mode}\"");
    let mut seen = String::new();
    for _ in 0..300 {
        seen = std::fs::read_to_string(f).unwrap_or_default();
        if seen.contains("\"scheme\":\"wallpaper\"") && seen.contains(&want) {
            break;
        }
        spectra_core::rt::time::sleep(std::time::Duration::from_millis(10)).await;
    }
    seen
}

#[spectra_core::rt::test]
async fn the_preview_on_the_driving_monitor_drives_the_colours() {
    use spectra_core::model::{Fit, WallpaperMap, WallpaperView};
    let d = tempfile::tempdir().unwrap();
    let night = d.path().join("night.png");
    image::RgbImage::from_pixel(160, 90, image::Rgb([0x0b, 0x2a, 0x4c]))
        .save(&night)
        .unwrap();
    let day = d.path().join("day.png");
    image::RgbImage::from_fn(160, 90, |x, _| {
        image::Rgb([200, 230, if x < 80 { 255 } else { 180 }])
    })
    .save(&day)
    .unwrap();
    let s = |p: &Path| p.to_string_lossy().into_owned();
    let f = d.path().join("spectra/theme.json");
    let bus = Bus::new();
    let h = spectra_core::rt::spawn(run(
        bus.clone(),
        theme("source = \"wallpaper\""),
        LookConfig::default(),
        files(&f),
    ));
    spectra_core::rt::time::sleep(std::time::Duration::from_millis(50)).await;
    let mut map = WallpaperMap::new();
    map.insert(
        "DP-1".into(),
        WallpaperView {
            path: Some(s(&night)),
            fit: Fit::default(),
        },
    );
    bus.publish(Event::slice(map));
    let seen = wait_mode(&f, "dark").await;
    assert!(seen.contains("\"mode\":\"dark\""), "applied: {seen}");
    // Another monitor's preview: nothing changes.
    bus.publish(Event::Client(ClientMsg::WallpaperPreview {
        path: Some(s(&day)),
        monitor: Some("DP-9".into()),
    }));
    spectra_core::rt::time::sleep(std::time::Duration::from_millis(400)).await;
    let seen = std::fs::read_to_string(&f).unwrap();
    assert!(seen.contains("\"mode\":\"dark\""), "other monitor: {seen}");
    // The driving monitor's preview: its colours.
    bus.publish(Event::Client(ClientMsg::WallpaperPreview {
        path: Some(s(&day)),
        monitor: Some("DP-1".into()),
    }));
    let seen = wait_mode(&f, "light").await;
    assert!(seen.contains("\"mode\":\"light\""), "preview: {seen}");
    // Esc: back to the applied picture's.
    bus.publish(Event::Client(ClientMsg::WallpaperPreview {
        path: None,
        monitor: Some("DP-1".into()),
    }));
    let seen = wait_mode(&f, "dark").await;
    h.abort();
    assert!(seen.contains("\"mode\":\"dark\""), "reverted: {seen}");
}

/// Waits until theme.json's text passes `ok`; returns what it saw.
async fn wait_file(f: &Path, ok: impl Fn(&str) -> bool) -> String {
    let mut seen = String::new();
    for _ in 0..300 {
        seen = std::fs::read_to_string(f).unwrap_or_default();
        if ok(&seen) {
            break;
        }
        spectra_core::rt::time::sleep(std::time::Duration::from_millis(10)).await;
    }
    seen
}

#[spectra_core::rt::test]
async fn a_preview_is_marked_and_its_pick_is_written_unmarked() {
    use spectra_core::model::{Fit, WallpaperMap, WallpaperView};
    let d = tempfile::tempdir().unwrap();
    let night = d.path().join("night.png");
    image::RgbImage::from_pixel(160, 90, image::Rgb([0x0b, 0x2a, 0x4c]))
        .save(&night)
        .unwrap();
    let day = d.path().join("day.png");
    image::RgbImage::from_pixel(160, 90, image::Rgb([200, 230, 255]))
        .save(&day)
        .unwrap();
    let s = |p: &Path| p.to_string_lossy().into_owned();
    let view = |p: &Path| {
        let mut map = WallpaperMap::new();
        map.insert(
            "DP-1".into(),
            WallpaperView {
                path: Some(s(p)),
                fit: Fit::default(),
            },
        );
        Event::slice(map)
    };
    let f = d.path().join("spectra/theme.json");
    let bus = Bus::new();
    let h = spectra_core::rt::spawn(run(
        bus.clone(),
        theme("source = \"wallpaper\""),
        LookConfig::default(),
        files(&f),
    ));
    spectra_core::rt::time::sleep(std::time::Duration::from_millis(50)).await;
    bus.publish(view(&night));
    let seen = wait_mode(&f, "dark").await;
    assert!(!seen.contains("\"preview\""), "applied: {seen}");
    bus.publish(Event::Client(ClientMsg::WallpaperPreview {
        path: Some(s(&day)),
        monitor: None,
    }));
    let seen = wait_mode(&f, "light").await;
    assert!(seen.contains("\"preview\":true"), "preview: {seen}");
    // Enter: the previewed picture is applied, then the preview ends. The
    // same colours, now as the pick.
    bus.publish(view(&day));
    bus.publish(Event::Client(ClientMsg::WallpaperPreview {
        path: None,
        monitor: None,
    }));
    let seen = wait_file(&f, |t| {
        t.contains("\"mode\":\"light\"") && !t.contains("\"preview\"")
    })
    .await;
    h.abort();
    assert!(
        seen.contains("\"mode\":\"light\"") && !seen.contains("\"preview\""),
        "picked: {seen}"
    );
}

#[spectra_core::rt::test]
async fn every_wallpaper_is_analysed_ahead_and_a_change_needs_no_decode() {
    use spectra_core::model::{Fit, WallpaperItem, WallpaperList, WallpaperMap, WallpaperView};
    let d = tempfile::tempdir().unwrap();
    let mut items = Vec::new();
    for (i, rgb) in [[10u8, 40, 80], [200, 120, 40], [30, 120, 60]]
        .iter()
        .enumerate()
    {
        let p = d.path().join(format!("w{i}.png"));
        image::RgbImage::from_pixel(64, 36, image::Rgb(*rgb))
            .save(&p)
            .unwrap();
        items.push(WallpaperItem {
            path: p.to_string_lossy().into_owned(),
            rel: format!("w{i}.png"),
            private: false,
            thumb: None,
        });
    }
    let seeds = d.path().join("seeds.json");
    let f = d.path().join("spectra/theme.json");
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let h = spectra_core::rt::spawn(run(
        bus.clone(),
        theme("source = \"wallpaper\""),
        LookConfig::default(),
        Files {
            seeds: Some(seeds.clone()),
            ..files(&f)
        },
    ));
    spectra_core::rt::time::sleep(std::time::Duration::from_millis(50)).await;
    bus.publish(Event::WallpaperListChanged(Arc::new(WallpaperList {
        dir: d.path().to_string_lossy().into_owned(),
        items: items.clone(),
        ..Default::default()
    })));
    // All three in the cache file, before any of them is shown.
    let mut n = 0;
    for _ in 0..200 {
        let text = std::fs::read_to_string(&seeds).unwrap_or_default();
        n = text.matches("\"seed\"").count();
        if n == 3 {
            break;
        }
        spectra_core::rt::time::sleep(std::time::Duration::from_millis(10)).await;
    }
    assert_eq!(
        n,
        3,
        "{}",
        std::fs::read_to_string(&seeds).unwrap_or_default()
    );
    // A change now: the scheme comes with no decode, tagged with its picture.
    // The picture is broken but keeps its cache key (path, mtime, size), so
    // a scheme can only come from the analysis made ahead.
    let pic = std::path::Path::new(&items[1].path);
    let meta = std::fs::metadata(pic).unwrap();
    std::fs::write(pic, vec![b'x'; meta.len() as usize]).unwrap();
    std::fs::File::options()
        .write(true)
        .open(pic)
        .unwrap()
        .set_modified(meta.modified().unwrap())
        .unwrap();
    let mut map = WallpaperMap::new();
    map.insert(
        "DP-1".into(),
        WallpaperView {
            path: Some(items[1].path.clone()),
            fit: Fit::default(),
        },
    );
    bus.publish(Event::slice(map));
    let shown = spectra_core::rt::time::timeout(std::time::Duration::from_secs(10), async {
        loop {
            if let Ok(e) = rx.recv().await
                && let Some(t) = e.part::<ThemeInfo>()
                && t.source.as_deref() == Some(items[1].path.as_str())
            {
                break;
            }
        }
    })
    .await;
    h.abort();
    assert!(shown.is_ok(), "no scheme from the cached analysis");
}

#[spectra_core::rt::test]
async fn follow_preview_off_ignores_the_picker() {
    use spectra_core::model::{Fit, WallpaperMap, WallpaperView};
    let d = tempfile::tempdir().unwrap();
    let night = d.path().join("night.png");
    image::RgbImage::from_pixel(160, 90, image::Rgb([0x0b, 0x2a, 0x4c]))
        .save(&night)
        .unwrap();
    let day = d.path().join("day.png");
    image::RgbImage::from_pixel(160, 90, image::Rgb([220, 235, 250]))
        .save(&day)
        .unwrap();
    let f = d.path().join("spectra/theme.json");
    let bus = Bus::new();
    let h = spectra_core::rt::spawn(run(
        bus.clone(),
        theme("source = \"wallpaper\"\nfollow_preview = false"),
        LookConfig::default(),
        files(&f),
    ));
    spectra_core::rt::time::sleep(std::time::Duration::from_millis(50)).await;
    let mut map = WallpaperMap::new();
    map.insert(
        "DP-1".into(),
        WallpaperView {
            path: Some(night.to_string_lossy().into_owned()),
            fit: Fit::default(),
        },
    );
    bus.publish(Event::slice(map));
    wait_mode(&f, "dark").await;
    bus.publish(Event::Client(ClientMsg::WallpaperPreview {
        path: Some(day.to_string_lossy().into_owned()),
        monitor: None,
    }));
    spectra_core::rt::time::sleep(std::time::Duration::from_millis(400)).await;
    let seen = std::fs::read_to_string(&f).unwrap();
    h.abort();
    assert!(seen.contains("\"mode\":\"dark\""), "{seen}");
}

#[test]
fn shipped_json_has_exactly_the_roles() {
    let c = shipped();
    assert_eq!(c.len(), 28 + PALETTE_ROLES.len());
    for r in THEME_ROLES {
        let v = &c[r];
        assert!(v.len() == 7 && v.starts_with('#'), "{r}: {v}");
    }
    assert_eq!(ThemeInfo::default().colours, c);
}

#[test]
fn resolve_shipped_and_unknown() {
    let (t, w) = resolve("catppuccin-macchiato", None);
    assert_eq!(t, ThemeInfo::default());
    assert!(w.is_none());
    let (t, w) = resolve("nope", None);
    assert_eq!(t.scheme, SHIPPED_SCHEME);
    assert!(w.unwrap().contains("nope"));
}

#[test]
fn user_file_wins_and_is_lowercased() {
    let d = tempfile::tempdir().unwrap();
    let mut c = shipped();
    c.insert("primary".into(), "#AABBCC".into());
    write_scheme(d.path(), "mine", &c);
    write_scheme(d.path(), "catppuccin-macchiato", &c);
    let (t, w) = resolve("mine", Some(d.path()));
    assert!(w.is_none(), "{w:?}");
    assert_eq!(t.scheme, "mine");
    assert_eq!(t.colours["primary"], "#aabbcc");
    let (t, _) = resolve("catppuccin-macchiato", Some(d.path()));
    assert_eq!(t.colours["primary"], "#aabbcc");
}

#[test]
fn extra_keys_in_user_file_ignored() {
    let d = tempfile::tempdir().unwrap();
    let mut c = shipped();
    c.insert("surfaceTint".into(), "#123456".into());
    write_scheme(d.path(), "mine", &c);
    let (t, w) = resolve("mine", Some(d.path()));
    assert!(w.is_none());
    assert_eq!(t.colours.len(), 28 + PALETTE_ROLES.len());
}

#[test]
fn missing_role_falls_back_with_warning() {
    let d = tempfile::tempdir().unwrap();
    let mut c = shipped();
    c.remove("onError");
    write_scheme(d.path(), "mine", &c);
    let (t, w) = resolve("mine", Some(d.path()));
    assert_eq!(t, ThemeInfo::default());
    let w = w.unwrap();
    assert!(w.starts_with("theme: ") && w.contains("onError"), "{w}");
}

#[test]
fn bad_colour_or_json_falls_back_with_warning() {
    let d = tempfile::tempdir().unwrap();
    for bad in ["red", "#fff", "#gggggg", "bac3ff"] {
        let mut c = shipped();
        c.insert("primary".into(), bad.into());
        write_scheme(d.path(), "mine", &c);
        let (t, w) = resolve("mine", Some(d.path()));
        assert_eq!(t, ThemeInfo::default(), "{bad}");
        let w = w.unwrap();
        assert!(w.contains("primary") && w.contains(bad), "{w}");
    }
    std::fs::write(d.path().join("broken.json"), "{").unwrap();
    let (t, w) = resolve("broken", Some(d.path()));
    assert_eq!(t, ThemeInfo::default());
    assert!(w.unwrap().starts_with("theme: "));
}

#[spectra_core::rt::test]
async fn run_publishes_both_events_once() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let h = spectra_core::rt::spawn(run(
        bus.clone(),
        ThemeConfig::default(),
        LookConfig {
            style: LookStyle::Outlined,
            font: LookFont::Inter,
            ..LookConfig::default()
        },
        Files::default(),
    ));
    let mut got = Vec::new();
    while got.len() < 2 {
        got.push(rx.recv().await.unwrap());
    }
    assert!(got.contains(&Event::slice(ThemeInfo::default())));
    assert!(got.contains(&Event::slice(LookInfo {
        style: LookStyle::Outlined,
        font: LookFont::Inter,
        ..LookInfo::default()
    })));
    h.abort();
}

#[test]
fn state_json_has_theme_and_look() {
    let v = serde_json::to_value(ThemeInfo::default()).unwrap();
    assert_eq!(v["scheme"], "catppuccin-macchiato");
    assert_eq!(v["colours"]["primary"], "#8aadf4");
    let look = LookInfo {
        style: LookStyle::Flat,
        font: LookFont::Geist,
        ..LookInfo::default()
    };
    assert_eq!(
        serde_json::to_value(look).unwrap(),
        serde_json::json!({"style":"flat","font":"geist","density":"comfortable","compact_below":{"width":1600,"height":1000}})
    );
}

#[test]
fn shipped_has_the_palette_roles() {
    let c = shipped();
    for (r, v) in [
        ("red", "#ed8796"),
        ("peach", "#f5a97f"),
        ("yellow", "#eed49f"),
        ("green", "#a6da95"),
        ("teal", "#8bd5ca"),
        ("sky", "#91d7e3"),
        ("blue", "#8aadf4"),
        ("mauve", "#c6a0f6"),
        ("pink", "#f5bde6"),
    ] {
        assert_eq!(c[r], v, "{r}");
    }
    assert_eq!(PALETTE_ROLES.len(), 9);
    for r in PALETTE_ROLES {
        assert!(c.contains_key(r), "{r}");
    }
}

#[test]
fn palette_roles_are_optional() {
    let d = tempfile::tempdir().unwrap();
    let mut c = shipped();
    for r in PALETTE_ROLES {
        c.remove(r);
    }
    write_scheme(d.path(), "plain", &c);
    let (t, w) = resolve("plain", Some(d.path()));
    assert!(w.is_none(), "{w:?}");
    assert_eq!(t.scheme, "plain");
    assert_eq!(t.colours.len(), 28);
    assert!(!t.colours.contains_key("green"));
    // Some present, some not: the present ones are kept (lower-cased).
    let mut c = shipped();
    c.remove("pink");
    c.insert("green".into(), "#00FF00".into());
    write_scheme(d.path(), "some", &c);
    let (t, w) = resolve("some", Some(d.path()));
    assert!(w.is_none(), "{w:?}");
    assert_eq!(t.colours["green"], "#00ff00");
    assert!(!t.colours.contains_key("pink"));
}

#[test]
fn bad_palette_role_falls_back_with_warning() {
    let d = tempfile::tempdir().unwrap();
    for bad in ["green", "#0f0", "#gggggg"] {
        let mut c = shipped();
        c.insert("green".into(), bad.into());
        write_scheme(d.path(), "mine", &c);
        let (t, w) = resolve("mine", Some(d.path()));
        assert_eq!(t, ThemeInfo::default(), "{bad}");
        let w = w.unwrap();
        assert!(w.starts_with("theme: ") && w.contains("green"), "{w}");
    }
    let mut raw: BTreeMap<String, serde_json::Value> = shipped()
        .into_iter()
        .map(|(k, v)| (k, serde_json::Value::String(v)))
        .collect();
    raw.insert("teal".into(), serde_json::json!(7));
    std::fs::write(
        d.path().join("num.json"),
        serde_json::to_string(&raw).unwrap(),
    )
    .unwrap();
    let (t, w) = resolve("num", Some(d.path()));
    assert_eq!(t, ThemeInfo::default());
    assert!(w.unwrap().contains("teal"));
}

#[spectra_core::rt::test]
async fn run_writes_the_theme_file() {
    let d = tempfile::tempdir().unwrap();
    let f = d.path().join("spectra/theme.json");
    let bus = spectra_core::bus::Bus::new();
    let look: LookConfig = toml::from_str("style = \"flat\"\nfont = \"inter\"").unwrap();
    let t = spectra_core::rt::spawn(run(bus, theme(""), look, files(&f)));
    for _ in 0..100 {
        if f.exists() {
            break;
        }
        spectra_core::rt::time::sleep(std::time::Duration::from_millis(10)).await;
    }
    t.abort();
    let v: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(&f).unwrap()).unwrap();
    assert_eq!(v["scheme"], "catppuccin-macchiato");
    assert_eq!(v["style"], "flat");
    assert_eq!(v["font"], "inter");
    assert_eq!(v["colours"]["primary"], "#8aadf4");
}

// A theme published later by any source (e.g. a wallpaper scheme)
// reaches the file at once, so the music app follows it live.
#[spectra_core::rt::test]
async fn a_later_theme_event_rewrites_the_file() {
    let d = tempfile::tempdir().unwrap();
    let f = d.path().join("spectra/theme.json");
    let bus = spectra_core::bus::Bus::new();
    let look: LookConfig = toml::from_str("").unwrap();
    let t = spectra_core::rt::spawn(run(bus.clone(), theme(""), look, files(&f)));
    for _ in 0..100 {
        if f.exists() {
            break;
        }
        spectra_core::rt::time::sleep(std::time::Duration::from_millis(10)).await;
    }
    let info = ThemeInfo {
        scheme: "wallpaper".into(),
        ..ThemeInfo::default()
    };
    bus.publish(Event::slice(info));
    let mut seen = String::new();
    for _ in 0..100 {
        seen = std::fs::read_to_string(&f).unwrap_or_default();
        if seen.contains("\"wallpaper\"") {
            break;
        }
        spectra_core::rt::time::sleep(std::time::Duration::from_millis(10)).await;
    }
    t.abort();
    assert!(seen.contains("\"scheme\":\"wallpaper\""), "{seen}");
}

#[test]
fn compact_below_is_a_screen_size() {
    let l: LookConfig = toml::from_str("").unwrap();
    assert_eq!(l.compact_below, "1600x1000");
    assert_eq!(l.compact_size(), ScreenSize::new(1600, 1000));
    let l: LookConfig = toml::from_str("compact_below = \"1440 x 900\"").unwrap();
    assert_eq!(l.compact_size(), ScreenSize::new(1440, 900));
    for bad in ["1600", "x900", "0x900", "1600x", "wide", "1600x1000x2"] {
        let t = format!("compact_below = \"{bad}\"");
        assert!(toml::from_str::<LookConfig>(&t).is_err(), "{bad}");
    }
}

//! Fixture pictures made here (no files checked in): a grey pencil sketch,
//! a sunset, a night sea, a pale day.

use super::*;
use crate::dynamic::cache::Cache;
use material_colors::hct::Hct;
use std::path::PathBuf;

fn save(dir: &Path, name: &str, f: impl Fn(u32, u32) -> [u8; 3]) -> PathBuf {
    let p = dir.join(name);
    image::RgbImage::from_fn(480, 270, |x, y| image::Rgb(f(x, y)))
        .save(&p)
        .unwrap();
    p
}

fn mix(a: [u8; 3], b: [u8; 3], t: f64) -> [u8; 3] {
    let m = |x: u8, y: u8| (f64::from(x) + (f64::from(y) - f64::from(x)) * t).round() as u8;
    [m(a[0], b[0]), m(a[1], b[1]), m(a[2], b[2])]
}

/// Warm paper with grey diagonal strokes (Caelestia: colourfulness ~5).
fn sketch(dir: &Path) -> PathBuf {
    save(dir, "sketch.png", |x, y| {
        if (x + y) % 37 < 2 || (x + 2 * y) % 53 < 2 {
            [0x7d, 0x78, 0x6c]
        } else {
            [0xe8, 0xe3, 0xd6]
        }
    })
}

/// Violet to orange sky, dark hills.
fn sunset(dir: &Path) -> PathBuf {
    save(dir, "sunset.png", |_, y| {
        let t = f64::from(y) / 270.0;
        if t > 0.75 {
            [0x33, 0x12, 0x32]
        } else if t < 0.4 {
            mix([0x2a, 0x1a, 0x4c], [0x86, 0x38, 0x6e], t / 0.4)
        } else {
            mix([0xee, 0x7f, 0x4c], [0xf8, 0xc5, 0x74], (t - 0.4) / 0.35)
        }
    })
}

/// Deep blues.
fn night(dir: &Path) -> PathBuf {
    save(dir, "night.png", |x, y| {
        mix(
            [0x03, 0x0c, 0x1a],
            [0x0f, 0x4a, 0x72],
            f64::from(y) / 270.0 * 0.7 + f64::from(x) / 480.0 * 0.3,
        )
    })
}

/// A bright, colourful day (light mode).
fn day(dir: &Path) -> PathBuf {
    save(dir, "day.png", |x, _| {
        mix([0xb8, 0xe0, 0xff], [0xff, 0xf0, 0xb0], f64::from(x) / 480.0)
    })
}

fn analysed(p: &Path) -> Analysis {
    analyse_picture(p, p, &mut Cache::open(None)).unwrap()
}

#[test]
fn grey_sketch_is_neutral_and_light() {
    let d = tempfile::tempdir().unwrap();
    let a = analysed(&sketch(d.path()));
    assert!(a.colourfulness < 10.0, "{}", a.colourfulness);
    assert_eq!(variant(VariantChoice::Auto, &a), Variant::Neutral);
    // Pale paper: Caelestia goes light.
    assert_eq!(mode(ModeChoice::Auto, &a), ThemeMode::Light);
}

#[test]
fn colourful_pictures_are_tonalspot() {
    let d = tempfile::tempdir().unwrap();
    for p in [sunset(d.path()), night(d.path())] {
        let a = analysed(&p);
        assert!(
            a.colourfulness >= 20.0,
            "{}: {}",
            p.display(),
            a.colourfulness
        );
        assert_eq!(variant(VariantChoice::Auto, &a), Variant::TonalSpot);
    }
}

#[test]
fn mode_follows_brightness() {
    let d = tempfile::tempdir().unwrap();
    assert_eq!(
        mode(ModeChoice::Auto, &analysed(&night(d.path()))),
        ThemeMode::Dark
    );
    assert_eq!(
        mode(ModeChoice::Auto, &analysed(&sunset(d.path()))),
        ThemeMode::Dark
    );
    assert_eq!(
        mode(ModeChoice::Auto, &analysed(&day(d.path()))),
        ThemeMode::Light
    );
    // A fixed mode wins.
    let a = analysed(&day(d.path()));
    assert_eq!(mode(ModeChoice::Dark, &a), ThemeMode::Dark);
}

#[test]
fn the_seed_comes_from_the_picture() {
    let d = tempfile::tempdir().unwrap();
    let a = analysed(&night(d.path()));
    let hue = Hct::new(Rgb::from_u32(a.seed)).get_hue();
    assert!((200.0..=270.0).contains(&hue), "night seed hue {hue}");
}

#[test]
fn scheme_is_named_wallpaper_and_carries_the_mode() {
    let d = tempfile::tempdir().unwrap();
    let a = analysed(&day(d.path()));
    let t = scheme(&a, &ThemeConfig::default());
    assert_eq!(t.scheme, SCHEME_NAME);
    assert_eq!(t.mode, ThemeMode::Light);
    assert!(t.colours.contains_key("surfaceContainer"));
    let t = scheme(
        &a,
        &ThemeConfig {
            mode: ModeChoice::Dark,
            ..ThemeConfig::default()
        },
    );
    assert_eq!(t.mode, ThemeMode::Dark);
}

#[test]
fn the_cache_spares_the_decode() {
    let d = tempfile::tempdir().unwrap();
    let pic = night(d.path());
    let file = d.path().join("cache/theme-seeds.json");
    let mut c = Cache::open(Some(file.clone()));
    let a = analyse_picture(&pic, &pic, &mut c).unwrap();
    // Cached by the picture: a broken decode source is not read again.
    let broken = d.path().join("broken.png");
    std::fs::write(&broken, "x").unwrap();
    let mut c = Cache::open(Some(file));
    assert_eq!(analyse_picture(&pic, &broken, &mut c).unwrap(), a);
    // Another picture is decoded (and fails on the broken source).
    let other = sunset(d.path());
    assert!(analyse_picture(&other, &broken, &mut c).is_err());
}

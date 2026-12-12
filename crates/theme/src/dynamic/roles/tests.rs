use super::*;
use crate::dynamic::contrast::ratio;
use spectra_core::model::THEME_ROLES;

const VARIANTS: [Variant; 9] = [
    Variant::TonalSpot,
    Variant::Vibrant,
    Variant::Expressive,
    Variant::Fidelity,
    Variant::Content,
    Variant::Neutral,
    Variant::Monochrome,
    Variant::Rainbow,
    Variant::FruitSalad,
];

/// Seeds across the wheel, a pale grey (the sketch case) and near-black.
const SEEDS: [u32; 8] = [
    0x2c5446, 0x713166, 0x134262, 0xcac5b8, 0xd02020, 0xe0c000, 0x808080, 0x0a0a0a,
];

fn rgb(m: &BTreeMap<String, String>, k: &str) -> Rgb {
    Rgb::from_u32(u32::from_str_radix(&m[k][1..], 16).unwrap())
}

fn all() -> impl Iterator<Item = (u32, Variant, ThemeMode, BTreeMap<String, String>)> {
    SEEDS.into_iter().flat_map(|s| {
        VARIANTS.into_iter().flat_map(move |v| {
            [ThemeMode::Dark, ThemeMode::Light]
                .into_iter()
                .map(move |mode| (s, v, mode, roles(Rgb::from_u32(s), v, mode, 0.0)))
        })
    })
}

#[test]
fn every_role_and_palette_role_is_hex() {
    for (s, v, mode, m) in all() {
        for r in THEME_ROLES.iter().chain(PALETTE_ROLES.iter()) {
            let c = m
                .get(*r)
                .unwrap_or_else(|| panic!("{s:06x} {v:?} {mode:?}: no {r}"));
            assert!(c.len() == 7 && c.starts_with('#'), "{r} = {c}");
        }
    }
}

#[test]
fn contrast_holds_for_every_seed_variant_and_mode() {
    for (s, v, mode, m) in all() {
        for (fg, bgs, min) in CHECKS {
            for bg in *bgs {
                let r = ratio(rgb(&m, fg), rgb(&m, bg));
                assert!(
                    r >= *min - 0.05,
                    "{s:06x} {v:?} {mode:?}: {fg} on {bg} = {r:.2}"
                );
            }
        }
        for p in PALETTE_ROLES {
            for bg in PALETTE_BGS {
                let r = ratio(rgb(&m, p), rgb(&m, bg));
                assert!(r >= 2.95, "{s:06x} {v:?} {mode:?}: {p} on {bg} = {r:.2}");
            }
        }
    }
}

fn tone_of(m: &BTreeMap<String, String>, k: &str) -> f64 {
    Hct::new(rgb(m, k)).get_tone()
}

#[test]
fn dark_cards_lift_off_the_bar_and_light_ones_too() {
    for (s, v, mode, m) in all() {
        let (bar, card, high) = (
            tone_of(&m, "surfaceContainer"),
            tone_of(&m, "surface"),
            tone_of(&m, "surfaceContainerHigh"),
        );
        assert!(card > bar, "{s:06x} {v:?} {mode:?}: card {card} bar {bar}");
        match mode {
            ThemeMode::Dark => assert!(high > card, "{s:06x} {v:?}: high {high} card {card}"),
            ThemeMode::Light => assert!(high < bar, "{s:06x} {v:?}: high {high} bar {bar}"),
        }
    }
}

#[test]
fn containers_stay_on_their_side() {
    for (s, v, mode, m) in all() {
        for c in [
            "primaryContainer",
            "secondaryContainer",
            "tertiaryContainer",
            "errorContainer",
        ] {
            let t = tone_of(&m, c);
            match mode {
                ThemeMode::Dark => assert!(t <= 40.5, "{s:06x} {v:?}: {c} tone {t}"),
                ThemeMode::Light => assert!(t >= 59.5, "{s:06x} {v:?}: {c} tone {t}"),
            }
        }
    }
}

#[test]
fn pale_seed_content_container_is_dark_in_dark_mode() {
    // A pale seed with content: Material gives a near-white primaryContainer.
    let m = roles(
        Rgb::from_u32(0xcac5b8),
        Variant::Content,
        ThemeMode::Dark,
        0.0,
    );
    assert!(tone_of(&m, "primaryContainer") <= 40.5);
}

#[test]
fn palette_keeps_its_meaning() {
    // Harmonised at most 15 degrees: yellow stays yellow, sky stays sky.
    let m = roles(
        Rgb::from_u32(0x713166),
        Variant::TonalSpot,
        ThemeMode::Dark,
        0.0,
    );
    for (name, hue) in PALETTE_ROLES.into_iter().zip(DARK_HUES) {
        let want = Hct::new(Rgb::from_u32(hue)).get_hue();
        let got = Hct::new(rgb(&m, name)).get_hue();
        let d = ((got - want + 540.0) % 360.0 - 180.0).abs();
        assert!(d <= 16.0, "{name}: {got} vs {want}");
    }
}

#[test]
fn light_mode_is_light() {
    let m = roles(
        Rgb::from_u32(0x134262),
        Variant::TonalSpot,
        ThemeMode::Light,
        0.0,
    );
    assert!(tone_of(&m, "surfaceContainer") > 85.0);
    assert!(tone_of(&m, "onSurface") < 20.0);
}

#[test]
fn neutral_is_quieter_than_tonalspot() {
    let seed = Rgb::from_u32(0x134262);
    let ts = roles(seed, Variant::TonalSpot, ThemeMode::Dark, 0.0);
    let ne = roles(seed, Variant::Neutral, ThemeMode::Dark, 0.0);
    let chroma = |m: &BTreeMap<String, String>| Hct::new(rgb(m, "primary")).get_chroma();
    assert!(chroma(&ne) < chroma(&ts));
}

/// The error roles are the scheme's red, not Material's fixed red: a
/// destructive row reads as the theme's `red` (as in a base16 scheme).
#[test]
fn error_roles_follow_the_red_role() {
    let hue = |c: Rgb| Hct::new(c).get_hue();
    for (s, v, mode, m) in all() {
        let red = rgb(&m, "red");
        if Hct::new(red).get_chroma() < 16.0 {
            continue;
        }
        for r in ["error", "errorContainer"] {
            let c = rgb(&m, r);
            if Hct::new(c).get_chroma() < 16.0 {
                continue;
            }
            let d = (hue(c) - hue(red)).abs();
            let d = d.min(360.0 - d);
            assert!(
                d < 15.0,
                "{s:06x} {v:?} {mode:?}: {r} {} vs red {}",
                m[r],
                m["red"]
            );
        }
    }
}

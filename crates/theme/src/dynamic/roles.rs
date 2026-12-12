//! A Material scheme made into Spectra's roles: the 28 roles and the
//! 9 palette roles, with Spectra's surface use and the contrast checks.

use std::collections::BTreeMap;

use material_colors::blend::harmonize;
use material_colors::color::Rgb;
use material_colors::dynamic_color::dynamic_scheme::DynamicScheme;
use material_colors::dynamic_color::variant::Variant;
use material_colors::hct::Hct;
use spectra_core::model::{PALETTE_ROLES, ThemeMode};

use super::contrast::ensure;

/// Catppuccin Macchiato's hues for the palette roles on dark schemes,
/// Latte's on light ones (as Caelestia uses Mocha/Latte), in PALETTE_ROLES order.
const DARK_HUES: [u32; 9] = [
    0xed8796, 0xf5a97f, 0xeed49f, 0xa6da95, 0x8bd5ca, 0x91d7e3, 0x8aadf4, 0xc6a0f6, 0xf5bde6,
];
const LIGHT_HUES: [u32; 9] = [
    0xd20f39, 0xfe640b, 0xdf8e1d, 0x40a02b, 0x179299, 0x04a5e5, 0x1e66f5, 0x8839ef, 0xea76cb,
];

/// Material's roles as Spectra uses them. Spectra's `surface` is the card
/// on the bar's `surfaceContainer`, one step lighter than Material's in dark
/// (Material: a darker page under containers); `surfaceContainerHigh` and
/// `Highest` (buttons, tracks) step away from the bar in both modes.
fn base(s: &DynamicScheme, dark: bool) -> Vec<(&'static str, Rgb)> {
    let (card, high, highest) = if dark {
        (
            s.surface_container_high(),
            s.surface_container_highest(),
            s.outline_variant(),
        )
    } else {
        (
            s.surface_bright(),
            s.surface_container_highest(),
            s.outline_variant(),
        )
    };
    vec![
        ("primary", s.primary()),
        ("onPrimary", s.on_primary()),
        ("primaryContainer", s.primary_container()),
        ("onPrimaryContainer", s.on_primary_container()),
        ("secondary", s.secondary()),
        ("onSecondary", s.on_secondary()),
        ("secondaryContainer", s.secondary_container()),
        ("onSecondaryContainer", s.on_secondary_container()),
        ("tertiary", s.tertiary()),
        ("onTertiary", s.on_tertiary()),
        ("tertiaryContainer", s.tertiary_container()),
        ("onTertiaryContainer", s.on_tertiary_container()),
        ("surface", card),
        ("surfaceContainerLowest", s.surface_container_lowest()),
        ("surfaceContainerLow", s.surface_container_low()),
        ("surfaceContainer", s.surface_container()),
        ("surfaceContainerHigh", high),
        ("surfaceContainerHighest", highest),
        ("onSurface", s.on_surface()),
        ("onSurfaceVariant", s.on_surface_variant()),
        ("outline", s.outline()),
        ("outlineVariant", s.outline_variant()),
        ("error", s.error()),
        ("onError", s.on_error()),
        ("errorContainer", s.error_container()),
        ("onErrorContainer", s.on_error_container()),
        ("shadow", Rgb::new(0, 0, 0)),
        ("scrim", Rgb::new(0, 0, 0)),
    ]
}

fn tone(c: Rgb, t: f64) -> Rgb {
    let h = Hct::new(c);
    Hct::from(h.get_hue(), h.get_chroma(), t).into()
}

/// Containers stay on the mode's side (dark: tone ≤ 40, light: ≥ 60), their
/// text on the other. Content/fidelity put a container at the seed's own
/// tone, so a pale seed gave a near-white container on a dark desktop.
fn keep_containers(m: &mut BTreeMap<&'static str, Rgb>, dark: bool) {
    for (c, on) in [
        ("primaryContainer", "onPrimaryContainer"),
        ("secondaryContainer", "onSecondaryContainer"),
        ("tertiaryContainer", "onTertiaryContainer"),
        ("errorContainer", "onErrorContainer"),
    ] {
        let t = Hct::new(m[c]).get_tone();
        if dark && t > 40.0 {
            m.insert(c, tone(m[c], 30.0));
            m.insert(on, tone(m[on], 90.0));
        } else if !dark && t < 60.0 {
            m.insert(c, tone(m[c], 90.0));
            m.insert(on, tone(m[on], 10.0));
        }
    }
}

/// Foreground, the backgrounds it must read on, the least ratio.
const CHECKS: &[(&str, &[&str], f64)] = &[
    (
        "onSurface",
        &[
            "surface",
            "surfaceContainer",
            "surfaceContainerLow",
            "surfaceContainerHigh",
        ],
        4.5,
    ),
    ("onSurfaceVariant", &["surface", "surfaceContainer"], 4.5),
    ("outline", &["surfaceContainer"], 3.0),
    ("primary", &["surfaceContainer", "surface"], 3.0),
    ("secondary", &["surfaceContainer", "surface"], 3.0),
    ("tertiary", &["surfaceContainer", "surface"], 3.0),
    ("error", &["surfaceContainer", "surface"], 3.0),
    ("onPrimary", &["primary"], 4.5),
    ("onSecondary", &["secondary"], 4.5),
    ("onTertiary", &["tertiary"], 4.5),
    ("onError", &["error"], 4.5),
    ("onPrimaryContainer", &["primaryContainer"], 4.5),
    ("onSecondaryContainer", &["secondaryContainer"], 4.5),
    ("onTertiaryContainer", &["tertiaryContainer"], 4.5),
    ("onErrorContainer", &["errorContainer"], 4.5),
];

/// Palette glyphs (sun, rain, calendar dots) read on the bar and on cards.
const PALETTE_BGS: [&str; 2] = ["surfaceContainer", "surface"];

pub fn roles(
    seed: Rgb,
    variant: Variant,
    mode: ThemeMode,
    contrast: f64,
) -> BTreeMap<String, String> {
    let dark = mode == ThemeMode::Dark;
    let s = DynamicScheme::by_variant(seed, &variant, dark, Some(contrast));
    let mut m: BTreeMap<&'static str, Rgb> = base(&s, dark).into_iter().collect();
    let hues = if dark { DARK_HUES } else { LIGHT_HUES };
    for (name, hue) in PALETTE_ROLES.into_iter().zip(hues) {
        m.insert(name, harmonize(Rgb::from_u32(hue), m["primary"]));
    }
    // Material's error is one fixed red on every seed; take the scheme's
    // red hue instead, so error rows match `red` (Material's tones kept).
    let red_hue = Hct::new(m["red"]).get_hue();
    for r in ["error", "onError", "errorContainer", "onErrorContainer"] {
        let h = Hct::new(m[r]);
        m.insert(r, Hct::from(red_hue, h.get_chroma(), h.get_tone()).into());
    }
    // Caelestia's neutral: every colour 15 chroma quieter (generator.py).
    if variant == Variant::Neutral {
        for c in m.values_mut() {
            let h = Hct::new(*c);
            *c = Hct::from(h.get_hue(), (h.get_chroma() - 15.0).max(0.0), h.get_tone()).into();
        }
    }
    keep_containers(&mut m, dark);
    for (fg, bgs, min) in CHECKS {
        for bg in *bgs {
            let fixed = ensure(m[fg], m[bg], *min);
            m.insert(fg, fixed);
        }
    }
    for name in PALETTE_ROLES {
        for bg in PALETTE_BGS {
            let fixed = ensure(m[name], m[bg], 3.0);
            m.insert(name, fixed);
        }
    }
    m.into_iter()
        .map(|(k, v)| (k.to_string(), format!("#{}", v.as_hex())))
        .collect()
}

#[cfg(test)]
mod tests;

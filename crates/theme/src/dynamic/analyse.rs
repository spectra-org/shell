//! What a wallpaper says about its scheme: the seed colour, how colourful it
//! is and how bright. The smart rules are caelestia-cli's
//! (caelestia/utils/colourfulness.py `get_variant`, utils/wallpaper.py
//! `get_smart_opts`; GPL-3.0): colourfulness < 10 neutral, < 20 content,
//! else tonalspot; light when the average colour's tone is over 60.

use material_colors::color::Rgb;
use material_colors::dynamic_color::variant::Variant;
use material_colors::hct::Hct;
use material_colors::quantize::{Quantizer, QuantizerCelebi};
use serde::{Deserialize, Serialize};
use spectra_core::model::ThemeMode;

use super::hist::Histogram;
use super::score::score;

/// One picture's numbers, cached per picture (`cache`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Analysis {
    /// The seed colour, `#rrggbb`-able.
    pub seed: u32,
    /// Hasler and Süsstrunk's colourfulness, as Caelestia computes it.
    pub colourfulness: f64,
    /// Tone (L*) of the average colour.
    pub tone: f64,
}

/// Caelestia's colourfulness (utils/colourfulness.py): spread and mean of
/// the red-green and yellow-blue opponent channels.
pub fn colourfulness(px: &[Rgb]) -> f64 {
    if px.is_empty() {
        return 0.0;
    }
    let n = px.len() as f64;
    let (rg, yb): (Vec<f64>, Vec<f64>) = px
        .iter()
        .map(|p| {
            let (r, g, b) = (f64::from(p.red), f64::from(p.green), f64::from(p.blue));
            ((r - g).abs(), (0.5 * (r + g) - b).abs())
        })
        .unzip();
    let mean = |v: &[f64]| v.iter().sum::<f64>() / n;
    let std = |v: &[f64], m: f64| (v.iter().map(|x| (x - m).powi(2)).sum::<f64>() / n).sqrt();
    let (mrg, myb) = (mean(&rg), mean(&yb));
    let (srg, syb) = (std(&rg, mrg), std(&yb, myb));
    (srg.powi(2) + syb.powi(2)).sqrt() + 0.3 * (mrg.powi(2) + myb.powi(2)).sqrt()
}

/// Tone of the average colour (Caelestia shrinks the thumbnail to one pixel).
pub fn mean_tone(px: &[Rgb]) -> f64 {
    if px.is_empty() {
        return 0.0;
    }
    let n = px.len() as f64;
    let avg =
        |f: fn(&Rgb) -> u8| (px.iter().map(|p| f64::from(f(p))).sum::<f64>() / n).round() as u8;
    let mean = Rgb::new(avg(|p| p.red), avg(|p| p.green), avg(|p| p.blue));
    Hct::new(mean).get_tone()
}

/// The seed, colourfulness and tone of a thumbnail's pixels.
pub fn analyse(px: &[Rgb]) -> Analysis {
    analyse_with_histogram(px).0
}

/// The analysis and the quantized colours it was scored from (kept to
/// merge several wallpapers, `combine`).
pub fn analyse_with_histogram(px: &[Rgb]) -> (Analysis, Histogram) {
    let q = QuantizerCelebi::quantize(px, 128);
    let counts: Histogram = q.color_to_count.iter().map(|(c, n)| (*c, *n)).collect();
    let a = Analysis {
        seed: seed_of(&counts).as_u32(),
        colourfulness: colourfulness(px),
        tone: mean_tone(px),
    };
    (a, counts)
}

/// Score's pick; a Google blue when there is nothing at all (Material's
/// fallback).
pub fn seed_of(counts: &[(Rgb, u32)]) -> Rgb {
    score(counts).map_or(Rgb::from_u32(0x4285f4), Rgb::from)
}

/// Caelestia's smart variant.
pub fn smart_variant(colourfulness: f64) -> Variant {
    if colourfulness < 10.0 {
        Variant::Neutral
    } else if colourfulness < 20.0 {
        Variant::Content
    } else {
        Variant::TonalSpot
    }
}

/// Caelestia's smart mode.
pub fn smart_mode(tone: f64) -> ThemeMode {
    if tone > 60.0 {
        ThemeMode::Light
    } else {
        ThemeMode::Dark
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn fill(c: Rgb, n: usize) -> Vec<Rgb> {
        vec![c; n]
    }

    #[test]
    fn flat_grey_has_no_colourfulness() {
        assert_eq!(colourfulness(&fill(Rgb::new(120, 120, 120), 50)), 0.0);
    }

    #[test]
    fn colourfulness_matches_the_formula() {
        // Half red, half blue: rg = 255|0, yb = 127.5|255.
        let mut px = fill(Rgb::new(255, 0, 0), 2);
        px.extend(fill(Rgb::new(0, 0, 255), 2));
        let c = colourfulness(&px);
        let want = (127.5f64.powi(2) + 63.75f64.powi(2)).sqrt()
            + 0.3 * (127.5f64.powi(2) + 191.25f64.powi(2)).sqrt();
        assert!((c - want).abs() < 1e-9, "{c} vs {want}");
    }

    #[test]
    fn thresholds_are_caelestias() {
        assert_eq!(smart_variant(9.99), Variant::Neutral);
        assert_eq!(smart_variant(10.0), Variant::Content);
        assert_eq!(smart_variant(19.99), Variant::Content);
        assert_eq!(smart_variant(20.0), Variant::TonalSpot);
        assert_eq!(smart_mode(60.0), ThemeMode::Dark);
        assert_eq!(smart_mode(60.01), ThemeMode::Light);
    }

    #[test]
    fn mean_tone_of_white_and_black() {
        assert!(mean_tone(&fill(Rgb::new(255, 255, 255), 3)) > 99.0);
        assert!(mean_tone(&fill(Rgb::new(0, 0, 0), 3)) < 1.0);
    }

    #[test]
    fn analyse_picks_the_colour() {
        let mut px = fill(Rgb::new(0x10, 0x30, 0x90), 400);
        px.extend(fill(Rgb::new(0x10, 0x10, 0x14), 600));
        let a = analyse(&px);
        let hue = Hct::new(Rgb::from_u32(a.seed)).get_hue();
        let want = Hct::new(Rgb::new(0x10, 0x30, 0x90)).get_hue();
        assert!((hue - want).abs() < 5.0, "{hue} vs {want}");
    }
}

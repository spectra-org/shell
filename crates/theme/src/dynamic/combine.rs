//! One analysis from several monitors' wallpapers (decision 122). Never an
//! average of colours (that is grey): `All` merges the pictures' quantized
//! colours and lets Score pick, so the seed is a real colour of one picture,
//! steered toward hues the monitors share.

use material_colors::color::Rgb;
use material_colors::hct::Hct;

use super::analyse::{Analysis, seed_of};
use super::hist::Histogram;
use crate::Wallpapers;

/// One monitor's picture.
#[derive(Clone, Debug)]
pub struct Part {
    pub analysis: Analysis,
    /// Needed by `All` and `Pick`; without it the seed alone stands in.
    pub hist: Option<Histogram>,
    pub weight: f64,
    /// The `[theme] monitor` one.
    pub main: bool,
}

/// Counts per picture after scaling: each picture's pixels add up to this
/// times its weight share.
const SCALE: f64 = 1_000_000.0;
/// Pixels below this chroma don't vote in `Pick` (backgrounds, greys).
const PICK_CHROMA: f64 = 15.0;
/// Score's hue window, ±.
const HUE_WINDOW: f64 = 15.0;

/// The analysis the scheme is made from; `None` without parts.
pub fn combine(parts: &[Part], how: Wallpapers) -> Option<Analysis> {
    let main = parts.iter().find(|p| p.main).or(parts.first())?;
    if parts.len() == 1 {
        return Some(main.analysis);
    }
    let total: f64 = parts.iter().map(|p| p.weight.max(0.0)).sum();
    let share = |p: &Part| {
        if total > 0.0 {
            p.weight.max(0.0) / total
        } else {
            1.0 / parts.len() as f64
        }
    };
    let mean = |f: fn(&Analysis) -> f64| parts.iter().map(|p| f(&p.analysis) * share(p)).sum();
    match how {
        Wallpapers::Main => Some(main.analysis),
        Wallpapers::All => Some(Analysis {
            seed: seed_of(&merged(parts, share)).as_u32(),
            colourfulness: mean(|a| a.colourfulness),
            tone: mean(|a| a.tone),
        }),
        Wallpapers::Nudge => {
            let h = Hct::new(Rgb::from_u32(main.analysis.seed));
            let chroma = mean(|a| Hct::new(Rgb::from_u32(a.seed)).get_chroma());
            let seed = Hct::from(h.get_hue(), chroma, h.get_tone());
            Some(Analysis {
                seed: Rgb::from(seed).as_u32(),
                ..main.analysis
            })
        }
        Wallpapers::Pick => Some(pick(parts, main, share)),
    }
}

/// Every picture's colours, scaled so each adds up to its weight share.
fn merged(parts: &[Part], share: impl Fn(&Part) -> f64) -> Histogram {
    let mut out = Histogram::new();
    for p in parts {
        let own;
        let h = match &p.hist {
            Some(h) => h,
            None => {
                own = vec![(Rgb::from_u32(p.analysis.seed), 1)];
                &own
            }
        };
        let sum: u64 = h.iter().map(|(_, n)| u64::from(*n)).sum();
        if sum == 0 {
            continue;
        }
        let scale = SCALE * share(p) / sum as f64;
        out.extend(
            h.iter()
                .map(|(c, n)| (*c, (f64::from(*n) * scale).round() as u32)),
        );
    }
    out
}

fn hue_distance(a: f64, b: f64) -> f64 {
    let d = (a - b).rem_euclid(360.0);
    d.min(360.0 - d)
}

/// The part whose seed's hue the most colourful pixels share; main first,
/// so it wins a tie.
fn pick(parts: &[Part], main: &Part, share: impl Fn(&Part) -> f64) -> Analysis {
    let colourful: Vec<(f64, f64)> = merged(parts, share)
        .into_iter()
        .map(|(c, n)| (Hct::new(c), f64::from(n)))
        .filter(|(h, _)| h.get_chroma() >= PICK_CHROMA)
        .map(|(h, n)| (h.get_hue(), n))
        .collect();
    let votes = |p: &Part| {
        let hue = Hct::new(Rgb::from_u32(p.analysis.seed)).get_hue();
        colourful
            .iter()
            .filter(|(h, _)| hue_distance(*h, hue) <= HUE_WINDOW)
            .map(|(_, n)| n)
            .sum::<f64>()
    };
    let mut best = (main, votes(main));
    for p in parts {
        let v = votes(p);
        if v > best.1 {
            best = (p, v);
        }
    }
    best.0.analysis
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::dynamic::analyse::analyse_with_histogram;

    /// A picture: `share` of it `fg`, the rest `bg`, a little noise.
    fn pic(bg: u32, fg: u32, share: f64) -> (Analysis, Histogram) {
        let (bg, fg) = (Rgb::from_u32(bg), Rgb::from_u32(fg));
        let n = 64 * 36;
        let px: Vec<Rgb> = (0..n)
            .map(|i| {
                let c = if (i as f64) < share * n as f64 {
                    fg
                } else {
                    bg
                };
                let j = ((i * 7919) % 9) as i16 - 4;
                let f = |v: u8| (i16::from(v) + j).clamp(0, 255) as u8;
                Rgb::new(f(c.red), f(c.green), f(c.blue))
            })
            .collect();
        analyse_with_histogram(&px)
    }

    fn part((a, h): (Analysis, Histogram), weight: f64, main: bool) -> Part {
        Part {
            analysis: a,
            hist: Some(h),
            weight,
            main,
        }
    }

    fn hue(seed: u32) -> f64 {
        Hct::new(Rgb::from_u32(seed)).get_hue()
    }

    fn chroma(seed: u32) -> f64 {
        Hct::new(Rgb::from_u32(seed)).get_chroma()
    }

    const DARK: u32 = 0x101014;

    #[test]
    fn nothing_gives_nothing_and_one_part_is_itself() {
        assert_eq!(combine(&[], Wallpapers::All), None);
        let p = part(pic(DARK, 0xc03030, 0.4), 1.0, false);
        for how in [
            Wallpapers::All,
            Wallpapers::Main,
            Wallpapers::Nudge,
            Wallpapers::Pick,
        ] {
            assert_eq!(combine(std::slice::from_ref(&p), how), Some(p.analysis));
        }
    }

    #[test]
    fn main_ignores_the_others() {
        let parts = [
            part(pic(DARK, 0x3050c0, 0.4), 1.0, false),
            part(pic(DARK, 0xc03030, 0.4), 1.0, true),
        ];
        assert_eq!(combine(&parts, Wallpapers::Main), Some(parts[1].analysis));
    }

    #[test]
    fn all_is_never_grey() {
        // Red, green and blue: their average pixel is grey; the merge picks
        // one of them at full chroma.
        let parts = [
            part(pic(DARK, 0xc03030, 0.4), 1.0, true),
            part(pic(DARK, 0x30a040, 0.4), 1.0, false),
            part(pic(DARK, 0x3050c0, 0.4), 1.0, false),
        ];
        let a = combine(&parts, Wallpapers::All).unwrap();
        assert!(chroma(a.seed) > 40.0, "#{:06x}", a.seed);
        assert!(
            parts
                .iter()
                .any(|p| hue_distance(hue(p.analysis.seed), hue(a.seed)) < 5.0),
            "#{:06x} is one picture's colour",
            a.seed
        );
    }

    #[test]
    fn all_follows_the_hue_the_monitors_share() {
        // Main is red; two others are blue: blue wins.
        let parts = [
            part(pic(DARK, 0xc03030, 0.4), 1.0, true),
            part(pic(DARK, 0x3050c0, 0.4), 1.0, false),
            part(pic(DARK, 0x3a58c8, 0.4), 1.0, false),
        ];
        let a = combine(&parts, Wallpapers::All).unwrap();
        assert!(
            hue_distance(hue(a.seed), hue(parts[1].analysis.seed)) < 10.0,
            "#{:06x}",
            a.seed
        );
    }

    #[test]
    fn weight_decides_between_two() {
        let red = pic(DARK, 0xf07070, 1.0);
        let blue = pic(DARK, 0x7090f0, 1.0);
        let a = combine(
            &[part(red.clone(), 1.0, true), part(blue.clone(), 4.0, false)],
            Wallpapers::All,
        )
        .unwrap();
        assert!(hue_distance(hue(a.seed), hue(blue.0.seed)) < 5.0);
        let a = combine(
            &[part(red.clone(), 4.0, true), part(blue, 1.0, false)],
            Wallpapers::All,
        )
        .unwrap();
        assert!(hue_distance(hue(a.seed), hue(red.0.seed)) < 5.0);
    }

    #[test]
    fn all_means_colourfulness_and_tone_by_weight() {
        let mut a = part(pic(DARK, 0xc03030, 0.4), 3.0, true);
        let mut b = part(pic(DARK, 0x3050c0, 0.4), 1.0, false);
        a.analysis.tone = 80.0;
        b.analysis.tone = 40.0;
        a.analysis.colourfulness = 10.0;
        b.analysis.colourfulness = 50.0;
        let r = combine(&[a, b], Wallpapers::All).unwrap();
        assert!((r.tone - 70.0).abs() < 1e-9);
        assert!((r.colourfulness - 20.0).abs() < 1e-9);
    }

    #[test]
    fn a_part_without_histogram_counts_by_its_seed() {
        let mut parts = [
            part(pic(DARK, 0xc03030, 0.4), 1.0, true),
            part(pic(DARK, 0x3050c0, 0.4), 1.0, false),
        ];
        parts[1].hist = None;
        assert!(combine(&parts, Wallpapers::All).is_some());
    }

    #[test]
    fn nudge_keeps_mains_hue_and_tone() {
        let parts = [
            part(pic(DARK, 0xc03030, 0.4), 1.0, true),
            part(pic(0x606060, 0x707070, 0.4), 1.0, false),
        ];
        let main = parts[0].analysis;
        let a = combine(&parts, Wallpapers::Nudge).unwrap();
        assert!(hue_distance(hue(a.seed), hue(main.seed)) < 3.0);
        let t = |s| Hct::new(Rgb::from_u32(s)).get_tone();
        assert!((t(a.seed) - t(main.seed)).abs() < 2.0);
        // A grey second monitor halves the chroma, roughly.
        assert!(chroma(a.seed) < chroma(main.seed) * 0.7);
        assert_eq!(a.tone, main.tone);
    }

    #[test]
    fn pick_takes_the_shared_hue_and_main_on_a_tie() {
        let red = pic(DARK, 0xc03030, 0.4);
        let blue = pic(DARK, 0x3050c0, 0.4);
        let a = combine(
            &[
                part(red.clone(), 1.0, true),
                part(blue.clone(), 1.0, false),
                part(blue.clone(), 1.0, false),
            ],
            Wallpapers::Pick,
        )
        .unwrap();
        assert_eq!(a, blue.0);
        let a = combine(
            &[part(blue.clone(), 1.0, false), part(red.clone(), 1.0, true)],
            Wallpapers::Pick,
        )
        .unwrap();
        assert_eq!(a, red.0);
    }
}

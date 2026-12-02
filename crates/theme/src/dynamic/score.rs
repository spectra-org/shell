//! The seed colour of a picture: caelestia-cli's Score
//! (caelestia/utils/material/score.py, GPL-3.0, like this repo), itself
//! Material's Score with its own last step: the first colour by score whose
//! chroma and tone pass a cutoff stepping down from 20, then Material's
//! disliked-colour fix. Ported to Rust on top of material-colors' HCT.

use material_colors::color::Rgb;
use material_colors::dislike::fix_if_disliked;
use material_colors::hct::Hct;

const TARGET_CHROMA: f64 = 48.0;
const WEIGHT_PROPORTION: f64 = 0.7;
const WEIGHT_CHROMA_ABOVE: f64 = 0.3;
const WEIGHT_CHROMA_BELOW: f64 = 0.1;

fn wrap(deg: i64) -> usize {
    deg.rem_euclid(360) as usize
}

/// The best seed of `colours` (colour, pixel count), or `None` for none.
/// Caelestia calls it unfiltered (`filter_enabled = False`), so this does too.
pub fn score(colours: &[(Rgb, u32)]) -> Option<Hct> {
    let total: u64 = colours.iter().map(|(_, n)| u64::from(*n)).sum();
    if total == 0 {
        return None;
    }
    let hcts: Vec<Hct> = colours.iter().map(|(c, _)| Hct::new(*c)).collect();
    let mut population = [0u64; 360];
    for (h, (_, n)) in hcts.iter().zip(colours) {
        // Python's int(): truncation.
        population[wrap(h.get_hue() as i64)] += u64::from(*n);
    }
    let mut excited = [0f64; 360];
    for (hue, pop) in population.iter().enumerate() {
        let share = *pop as f64 / total as f64;
        for i in (hue as i64 - 14)..(hue as i64 + 16) {
            excited[wrap(i)] += share;
        }
    }
    let mut scored: Vec<(Hct, f64)> = hcts
        .into_iter()
        .map(|h| {
            let share = excited[wrap(h.get_hue().round() as i64)];
            let weight = if h.get_chroma() < TARGET_CHROMA {
                WEIGHT_CHROMA_BELOW
            } else {
                WEIGHT_CHROMA_ABOVE
            };
            let s = share * 100.0 * WEIGHT_PROPORTION + (h.get_chroma() - TARGET_CHROMA) * weight;
            (h, s)
        })
        .collect();
    // Stable, highest first (Python's sort(reverse=True) keeps ties in order).
    scored.sort_by(|a, b| b.1.total_cmp(&a.1));
    for cutoff in (0..=20).rev() {
        let c = f64::from(cutoff);
        if let Some((h, _)) = scored
            .iter()
            .find(|(h, _)| h.get_chroma() > c && h.get_tone() > c * 3.0)
        {
            return Some(fix_if_disliked(*h));
        }
    }
    scored.first().map(|(h, _)| fix_if_disliked(*h))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hex(h: &Hct) -> String {
        format!("{}", Rgb::from(*h).as_hex())
    }

    #[test]
    fn empty_has_no_seed() {
        assert!(score(&[]).is_none());
    }

    #[test]
    fn the_common_colourful_one_wins_over_grey() {
        let blue = Rgb::new(0x20, 0x50, 0xd0);
        let grey = Rgb::new(0x80, 0x80, 0x80);
        let s = score(&[(grey, 900), (blue, 100)]).unwrap();
        assert!(
            (s.get_hue() - Hct::new(blue).get_hue()).abs() < 1.0,
            "{}",
            hex(&s)
        );
    }

    #[test]
    fn grey_only_still_gives_a_seed() {
        let s = score(&[(Rgb::new(0x80, 0x80, 0x80), 10)]).unwrap();
        assert!(s.get_chroma() < 5.0);
    }

    #[test]
    fn disliked_dark_yellow_green_is_lightened() {
        // Hue ~100, chroma > 16, tone < 65: Material lifts it to tone 70.
        let olive = Hct::from(100.0, 40.0, 40.0);
        let s = score(&[(Rgb::from(olive), 10)]).unwrap();
        assert!((s.get_tone() - 70.0).abs() < 1.0);
    }
}

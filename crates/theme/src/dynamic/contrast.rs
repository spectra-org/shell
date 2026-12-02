//! WCAG contrast, and moving a colour's tone until it reads on a background.

use material_colors::color::Rgb;
use material_colors::hct::Hct;

fn luminance(c: Rgb) -> f64 {
    let lin = |v: u8| {
        let s = f64::from(v) / 255.0;
        if s <= 0.04045 {
            s / 12.92
        } else {
            ((s + 0.055) / 1.055).powf(2.4)
        }
    };
    0.2126 * lin(c.red) + 0.7152 * lin(c.green) + 0.0722 * lin(c.blue)
}

/// The WCAG 2 contrast ratio, 1 to 21.
pub fn ratio(a: Rgb, b: Rgb) -> f64 {
    let (x, y) = (luminance(a), luminance(b));
    (x.max(y) + 0.05) / (x.min(y) + 0.05)
}

/// `fg` with its tone moved away from `bg` (hue and chroma kept) until the
/// ratio is at least `min`; `fg` itself when it already is. Gives the
/// extreme tone when nothing reaches `min`.
pub fn ensure(fg: Rgb, bg: Rgb, min: f64) -> Rgb {
    if ratio(fg, bg) >= min {
        return fg;
    }
    let h = Hct::new(fg);
    let up = Hct::new(bg).get_tone() < 50.0;
    let mut tone = h.get_tone();
    loop {
        tone = if up { tone + 1.0 } else { tone - 1.0 };
        let c: Rgb = Hct::from(h.get_hue(), h.get_chroma(), tone.clamp(0.0, 100.0)).into();
        if ratio(c, bg) >= min || !(0.0..=100.0).contains(&tone) {
            return c;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn black_on_white_is_21() {
        let r = ratio(Rgb::new(0, 0, 0), Rgb::new(255, 255, 255));
        assert!((r - 21.0).abs() < 1e-9);
        assert!((ratio(Rgb::new(9, 9, 9), Rgb::new(9, 9, 9)) - 1.0).abs() < 1e-9);
    }

    #[test]
    fn ensure_lightens_on_dark_and_darkens_on_light() {
        let dark = Rgb::new(0x1e, 0x20, 0x30);
        let dim = Rgb::new(0x40, 0x48, 0x60);
        let up = ensure(dim, dark, 4.5);
        assert!(ratio(up, dark) >= 4.5);
        assert!(Hct::new(up).get_tone() > Hct::new(dim).get_tone());
        let light = Rgb::new(0xf0, 0xf0, 0xf4);
        let pale = Rgb::new(0xd0, 0xd0, 0xe0);
        let down = ensure(pale, light, 4.5);
        assert!(ratio(down, light) >= 4.5);
    }

    #[test]
    fn ensure_keeps_a_passing_colour() {
        let c = Rgb::new(0xca, 0xd3, 0xf5);
        assert_eq!(ensure(c, Rgb::new(0x1e, 0x20, 0x30), 4.5), c);
    }
}

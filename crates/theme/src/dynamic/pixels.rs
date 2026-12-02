//! A picture as a small thumbnail's pixels: what Caelestia analyses
//! (a 128 px thumbnail, aspect kept).

use std::path::Path;

use anyhow::Context;
use image::imageops::FilterType;
use material_colors::color::Rgb;

/// The longest side of the analysed thumbnail.
pub const SIZE: u32 = 128;

/// Decodes `path` and shrinks it to fit `SIZE` (never grows it).
pub fn load(path: &Path) -> anyhow::Result<Vec<Rgb>> {
    let img = image::ImageReader::open(path)
        .with_context(|| format!("{}", path.display()))?
        .with_guessed_format()
        .with_context(|| format!("{}", path.display()))?
        .decode()
        .with_context(|| format!("{}", path.display()))?;
    let small = if img.width() > SIZE || img.height() > SIZE {
        img.resize(SIZE, SIZE, FilterType::Triangle)
    } else {
        img
    };
    Ok(small
        .to_rgb8()
        .pixels()
        .map(|p| Rgb::new(p[0], p[1], p[2]))
        .collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn shrinks_and_keeps_the_aspect() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("w.png");
        image::RgbImage::from_pixel(640, 360, image::Rgb([10, 20, 30]))
            .save(&p)
            .unwrap();
        let px = load(&p).unwrap();
        assert_eq!(px.len(), 128 * 72);
        assert_eq!(px[0], Rgb::new(10, 20, 30));
    }

    #[test]
    fn small_pictures_stay() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("w.png");
        image::RgbImage::from_pixel(4, 2, image::Rgb([1, 2, 3]))
            .save(&p)
            .unwrap();
        assert_eq!(load(&p).unwrap().len(), 8);
    }

    #[test]
    fn missing_or_bad_files_are_errors() {
        let d = tempfile::tempdir().unwrap();
        assert!(load(&d.path().join("nope.jpg")).is_err());
        let p = d.path().join("bad.jpg");
        std::fs::write(&p, "not a picture").unwrap();
        assert!(load(&p).is_err());
    }
}

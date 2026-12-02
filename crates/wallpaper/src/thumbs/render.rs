//! The `image` crate adapter: decode a picture (JPEG, PNG, WebP: what the
//! scan lists), scale it to cover `WIDTH` x `HEIGHT` and crop the middle (the
//! strip draws it PreserveAspectCrop), write a JPEG atomically.

use std::io::BufWriter;
use std::path::Path;

use anyhow::Context;
use image::codecs::jpeg::JpegEncoder;
use image::{DynamicImage, ImageReader, imageops};

use super::{HEIGHT, WIDTH};

pub fn render(src: &Path, dst: &Path) -> anyhow::Result<()> {
    let img = ImageReader::open(src)?
        .with_guessed_format()?
        .decode()
        .with_context(|| format!("decode {}", src.display()))?;
    let thumb = cover(&img, WIDTH, HEIGHT);
    let tmp = dst.with_extension("tmp");
    let res = std::fs::File::create(&tmp)
        .map_err(anyhow::Error::from)
        .and_then(|out| {
            JpegEncoder::new_with_quality(BufWriter::new(out), 85)
                .encode_image(&thumb)
                .context("encode")
        })
        .and_then(|()| std::fs::rename(&tmp, dst).map_err(Into::into));
    if res.is_err() {
        let _ = std::fs::remove_file(&tmp);
    }
    res
}

/// Scaled (a fast box-like filter, fine at this size) so both sides cover
/// the target, then the middle cut out. Never upscaled: a small picture
/// stays small (the strip scales it).
fn cover(img: &DynamicImage, w: u32, h: u32) -> DynamicImage {
    let (iw, ih) = (img.width().max(1), img.height().max(1));
    let scale = f64::max(f64::from(w) / f64::from(iw), f64::from(h) / f64::from(ih)).min(1.0);
    let sw = ((f64::from(iw) * scale).round() as u32).max(1);
    let sh = ((f64::from(ih) * scale).round() as u32).max(1);
    let scaled = imageops::thumbnail(&img.to_rgb8(), sw, sh);
    let (cw, ch) = (w.min(sw), h.min(sh));
    let cropped = imageops::crop_imm(&scaled, (sw - cw) / 2, (sh - ch) / 2, cw, ch).to_image();
    DynamicImage::ImageRgb8(cropped)
}

#[cfg(test)]
mod tests {
    use super::*;
    use image::{ImageFormat, RgbImage};

    #[test]
    fn covers_and_crops() {
        let d = tempfile::tempdir().unwrap();
        let src = d.path().join("wide.png");
        RgbImage::from_pixel(2400, 800, image::Rgb([200, 30, 30]))
            .save_with_format(&src, ImageFormat::Png)
            .unwrap();
        let dst = d.path().join("t.jpg");
        render(&src, &dst).unwrap();
        let t = image::open(&dst).unwrap();
        assert_eq!((t.width(), t.height()), (WIDTH, HEIGHT));
        assert!(!dst.with_extension("tmp").exists());
    }

    #[test]
    fn small_stays_small() {
        let d = tempfile::tempdir().unwrap();
        let src = d.path().join("s.jpg");
        RgbImage::from_pixel(100, 50, image::Rgb([0, 0, 0]))
            .save_with_format(&src, ImageFormat::Jpeg)
            .unwrap();
        let dst = d.path().join("t.jpg");
        render(&src, &dst).unwrap();
        let t = image::open(&dst).unwrap();
        assert_eq!((t.width(), t.height()), (100, 50));
    }

    #[test]
    fn not_a_picture_fails_and_leaves_nothing() {
        let d = tempfile::tempdir().unwrap();
        let src = d.path().join("x.jpg");
        std::fs::write(&src, "not a jpeg").unwrap();
        let dst = d.path().join("t.jpg");
        assert!(render(&src, &dst).is_err());
        assert!(!dst.exists());
        assert!(!dst.with_extension("tmp").exists());
    }
}

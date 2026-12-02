//! The wallpaper as the colour source, Caelestia's "dynamic" scheme:
//! a seed from a small thumbnail (Celebi quantizer + caelestia-cli's Score),
//! a Material scheme of the configured variant (or caelestia-cli's smart
//! pick), dark or light (configured, or smart), mapped onto Spectra's roles
//! with contrast checks. Credit: caelestia-cli (GPL-3.0) for the smart rules
//! and the Score; material-colors (MIT/Apache) for the Material maths.

pub mod analyse;
pub mod cache;
pub mod combine;
mod contrast;
pub mod debug;
pub mod follow;
mod gather;
pub mod hist;
mod pixels;
mod roles;
mod run;
mod score;

use std::path::Path;

use material_colors::color::Rgb;
use material_colors::dynamic_color::variant::Variant;
use spectra_core::model::{ThemeInfo, ThemeMode};

use crate::{ModeChoice, ThemeConfig, VariantChoice};
pub use analyse::Analysis;
pub use run::follow_wallpaper;

/// The scheme name a wallpaper scheme carries in theme.json and the state.
pub const SCHEME_NAME: &str = "wallpaper";

pub fn variant(choice: VariantChoice, a: &Analysis) -> Variant {
    match choice {
        VariantChoice::Auto => analyse::smart_variant(a.colourfulness),
        VariantChoice::TonalSpot => Variant::TonalSpot,
        VariantChoice::Vibrant => Variant::Vibrant,
        VariantChoice::Expressive => Variant::Expressive,
        VariantChoice::Fidelity => Variant::Fidelity,
        VariantChoice::Content => Variant::Content,
        VariantChoice::Neutral => Variant::Neutral,
        VariantChoice::Monochrome => Variant::Monochrome,
        VariantChoice::Rainbow => Variant::Rainbow,
        VariantChoice::FruitSalad => Variant::FruitSalad,
    }
}

pub fn mode(choice: ModeChoice, a: &Analysis) -> ThemeMode {
    match choice {
        ModeChoice::Auto => analyse::smart_mode(a.tone),
        ModeChoice::Dark => ThemeMode::Dark,
        ModeChoice::Light => ThemeMode::Light,
    }
}

/// The theme for an analysed picture under `cfg`.
pub fn scheme(a: &Analysis, cfg: &ThemeConfig) -> ThemeInfo {
    let m = mode(cfg.mode, a);
    ThemeInfo {
        scheme: SCHEME_NAME.into(),
        colours: roles::roles(
            Rgb::from_u32(a.seed),
            variant(cfg.variant, a),
            m,
            cfg.contrast,
        ),
        mode: m,
        source: None,
        preview: false,
    }
}

/// `picture`'s analysis: from the cache, else decoded from `decode` (its
/// thumbnail, or the picture itself) and cached.
pub fn analyse_picture(
    picture: &Path,
    decode: &Path,
    cache: &mut cache::Cache,
) -> anyhow::Result<Analysis> {
    let key = cache::key(picture, &std::fs::metadata(picture)?);
    if let Some(a) = cache.get(&key) {
        return Ok(a);
    }
    let (a, _) = analyse_file(decode)?;
    cache.put(key, a);
    cache.save();
    Ok(a)
}

/// Decodes and analyses one picture (no cache); for the blocking pool.
pub fn analyse_file(decode: &Path) -> anyhow::Result<(Analysis, hist::Histogram)> {
    Ok(analyse::analyse_with_histogram(&pixels::load(decode)?))
}

/// A picture's thumbnail pixels, as the analysis sees them (examples).
pub fn load_pixels(path: &Path) -> anyhow::Result<Vec<Rgb>> {
    pixels::load(path)
}

/// The cache key of `picture` (path, mtime, size), `None` when it is gone.
pub fn picture_key(picture: &str) -> Option<String> {
    let p = Path::new(picture);
    Some(cache::key(p, &std::fs::metadata(p).ok()?))
}

#[cfg(test)]
mod tests;

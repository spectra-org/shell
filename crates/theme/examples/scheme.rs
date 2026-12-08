//! Prints the theme.json a wallpaper (or a seed colour) gives, for the
//! gallery's light and dark checks:
//!   cargo run -p spectra-theme --example scheme -- <picture|#rrggbb> [variant] [mode]
//! variant: auto (default) | tonalspot | vibrant | … ; mode: auto | dark | light.

use std::path::Path;

use spectra_core::model::{LookFont, LookInfo, LookStyle};
use spectra_theme::ThemeConfig;
use spectra_theme::dynamic::{Analysis, analyse_picture, cache::Cache, scheme};

fn main() -> anyhow::Result<()> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let src = args.first().map(String::as_str).unwrap_or("#134262");
    let toml = format!(
        "variant = \"{}\"\nmode = \"{}\"",
        args.get(1).map_or("auto", String::as_str),
        args.get(2).map_or("auto", String::as_str)
    );
    let cfg: ThemeConfig = toml::from_str(&toml)?;
    let a = match src.strip_prefix('#') {
        Some(hex) => Analysis {
            seed: u32::from_str_radix(hex, 16)?,
            // A seed alone: colourful and dark unless asked otherwise.
            colourfulness: 30.0,
            tone: 30.0,
        },
        None => analyse_picture(Path::new(src), Path::new(src), &mut Cache::open(None))?,
    };
    let look = LookInfo {
        style: LookStyle::Filled,
        font: LookFont::Rubik,
        ..LookInfo::default()
    };
    eprintln!(
        "seed #{:06x}, colourfulness {:.1}, tone {:.1}",
        a.seed, a.colourfulness, a.tone
    );
    println!(
        "{}",
        spectra_theme::theme_file_json(&scheme(&a, &cfg), &look, false, None)
    );
    Ok(())
}

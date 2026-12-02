//! Decision 122's measurement: the seed several wallpapers give under each
//! `[theme] wallpapers` value, and how long a change takes from the caches
//! (histogram files read + merge + Score, and the whole scheme):
//!   cargo run --release -p spectra-theme --example multi_wall -- [<a> <b> <c> ...]
//! Pictures go in threes, the first standing for the main monitor; with
//! none, only the synthetic triples.

use std::path::Path;
use std::time::Instant;

use material_colors::color::Rgb;
use material_colors::hct::Hct;
use spectra_theme::dynamic::analyse::{Analysis, analyse_with_histogram};
use spectra_theme::dynamic::combine::{Part, combine};
use spectra_theme::dynamic::hist::{Histogram, Store};
use spectra_theme::dynamic::{load_pixels, scheme};
use spectra_theme::{ThemeConfig, Wallpapers};

/// A 128x72 picture: `bg` with `fg` over `share` of it, a little noise.
fn synth(bg: u32, fg: u32, share: f64) -> Vec<Rgb> {
    let (bg, fg) = (Rgb::from_u32(bg), Rgb::from_u32(fg));
    let n = 128 * 72;
    (0..n)
        .map(|i| {
            let c = if (i as f64) < share * n as f64 {
                fg
            } else {
                bg
            };
            let j = ((i * 7919) % 13) as i16 - 6;
            let f = |v: u8| (i16::from(v) + j).clamp(0, 255) as u8;
            Rgb::new(f(c.red), f(c.green), f(c.blue))
        })
        .collect()
}

fn hct(seed: u32) -> String {
    let h = Hct::new(Rgb::from_u32(seed));
    format!(
        "#{:06x} (h{:.0} c{:.0} t{:.0})",
        seed & 0xff_ffff,
        h.get_hue(),
        h.get_chroma(),
        h.get_tone()
    )
}

fn run(name: &str, pics: &[Vec<Rgb>]) {
    println!("== {name}");
    let analysed: Vec<(Analysis, Histogram)> =
        pics.iter().map(|p| analyse_with_histogram(p)).collect();
    let parts: Vec<Part> = analysed
        .iter()
        .enumerate()
        .map(|(i, (a, h))| Part {
            analysis: *a,
            hist: Some(h.clone()),
            weight: 1.0,
            main: i == 0,
        })
        .collect();
    for (i, (a, _)) in analysed.iter().enumerate() {
        println!("  picture {}        {}", i + 1, hct(a.seed));
    }
    for how in [
        Wallpapers::Main,
        Wallpapers::All,
        Wallpapers::Nudge,
        Wallpapers::Pick,
    ] {
        let a = combine(&parts, how).unwrap();
        println!(
            "  {:<16} {}  colourfulness {:.1} tone {:.1}",
            format!("{how:?}"),
            hct(a.seed),
            a.colourfulness,
            a.tone
        );
    }
    // Timing, as the daemon does it on a change: three histogram files read,
    // merged and scored, then the scheme built.
    let dir = tempfile::tempdir().unwrap();
    let store = Store::new(Some(dir.path().to_path_buf()));
    for (i, (_, h)) in analysed.iter().enumerate() {
        store.put(&format!("k{i}"), h);
    }
    const N: u32 = 2000;
    let t = Instant::now();
    for _ in 0..N {
        std::hint::black_box(combine(&parts, Wallpapers::All));
    }
    let merge = t.elapsed() / N;
    let cfg = ThemeConfig::default();
    let t = Instant::now();
    for _ in 0..N {
        let parts: Vec<Part> = (0..analysed.len())
            .map(|i| Part {
                analysis: analysed[i].0,
                hist: store.get(&format!("k{i}")),
                weight: 1.0,
                main: i == 0,
            })
            .collect();
        let a = combine(&parts, Wallpapers::All).unwrap();
        std::hint::black_box(scheme(&a, &cfg));
    }
    let whole = t.elapsed() / N;
    let t = Instant::now();
    for _ in 0..N {
        std::hint::black_box(scheme(&parts[0].analysis, &cfg));
    }
    let one = t.elapsed() / N;
    println!(
        "  time: merge + Score {merge:?}; files read + merge + Score + scheme {whole:?} (one picture's scheme alone {one:?})"
    );
}

fn main() -> anyhow::Result<()> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    for t in args.chunks(3) {
        let pics = t
            .iter()
            .map(|p| load_pixels(Path::new(p)))
            .collect::<anyhow::Result<Vec<_>>>()?;
        let names: Vec<&str> = t
            .iter()
            .map(|p| {
                Path::new(p)
                    .file_stem()
                    .and_then(|s| s.to_str())
                    .unwrap_or(p)
            })
            .collect();
        run(&names.join(" + "), &pics);
    }
    run(
        "synthetic red + green + blue (on near-black)",
        &[
            synth(0x101014, 0xc03030, 0.4),
            synth(0x101014, 0x30a040, 0.4),
            synth(0x101014, 0x3050c0, 0.4),
        ],
    );
    run(
        "synthetic sunset + ocean + fog",
        &[
            synth(0x40202a, 0xe08040, 0.5),
            synth(0x0c2a3a, 0x2a9aa8, 0.5),
            synth(0x8a8c90, 0x9ea0a4, 0.5),
        ],
    );
    run(
        "synthetic blue + blue-violet + teal (similar)",
        &[
            synth(0x0e1424, 0x3a6ad0, 0.4),
            synth(0x141024, 0x6a4ad0, 0.4),
            synth(0x0e1e24, 0x2a9ab0, 0.4),
        ],
    );
    Ok(())
}

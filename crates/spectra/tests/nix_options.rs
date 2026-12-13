//! The generated home-manager options match the Rust config types.
//! After changing a config type: run tools/nix-options/gen (or this test with
//! SPECTRA_BLESS=1) and commit nix/options/generated/ and docs/options.md.

use std::path::Path;

use spectra::schema::{File, nix};

#[test]
fn generated_nix_options_match_the_rust_config_types() {
    let dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../nix/options/generated");
    let bless = std::env::var_os("SPECTRA_BLESS").is_some_and(|v| v == "1");
    let mut stale = Vec::new();
    for f in File::ALL {
        let path = dir.join(format!("{}.nix", f.name()));
        let want = nix::render(f);
        if bless {
            std::fs::create_dir_all(&dir).unwrap();
            std::fs::write(&path, &want).unwrap();
            continue;
        }
        if std::fs::read_to_string(&path).ok().as_deref() != Some(want.as_str()) {
            stale.push(path.display().to_string());
        }
    }
    // The settings window's option index (178), from the same types.
    let index = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../..")
        .join(spectra::schema::index::PATH);
    let want = spectra::schema::index::render();
    if bless {
        std::fs::write(&index, &want).unwrap();
    } else if std::fs::read_to_string(&index).ok().as_deref() != Some(want.as_str()) {
        stale.push(index.display().to_string());
    }
    assert!(
        stale.is_empty(),
        "out of date (the Rust config types changed): {stale:?}\nrun tools/nix-options/gen and commit the result"
    );
}

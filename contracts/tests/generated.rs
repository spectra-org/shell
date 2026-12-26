//! The generated files match the contracts; `tools/contracts/gen` rewrites
//! them (SPECTRA_BLESS=1), and nothing stale stays beside them.

use std::path::{Path, PathBuf};

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("..")
}

#[test]
fn generated_files_are_in_sync() {
    let bless = std::env::var_os("SPECTRA_BLESS").is_some();
    let files = spectra_contracts::codegen::files();
    let mut stale = Vec::new();
    for (rel, text) in &files {
        let p = root().join(rel);
        if bless {
            std::fs::create_dir_all(p.parent().unwrap()).unwrap();
            std::fs::write(&p, text).unwrap();
        } else if std::fs::read_to_string(&p).ok().as_deref() != Some(text.as_str()) {
            stale.push(rel.display().to_string());
        }
    }
    for dir in ["shell/contracts", "docs/contracts"] {
        for e in std::fs::read_dir(root().join(dir))
            .into_iter()
            .flatten()
            .flatten()
        {
            let rel = PathBuf::from(dir).join(e.file_name());
            if e.path().is_file() && !files.iter().any(|(r, _)| *r == rel) {
                if bless {
                    std::fs::remove_file(e.path()).unwrap();
                } else {
                    stale.push(format!("{} (no contract makes it)", rel.display()));
                }
            }
        }
    }
    assert!(
        stale.is_empty(),
        "out of date: {stale:?}\nrun tools/contracts/gen and commit the result"
    );
}

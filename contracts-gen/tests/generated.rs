//! The generated files match the contracts; `tools/contracts/gen` rewrites
//! them (SPECTRA_BLESS=1), and nothing stale stays beside them.

use std::path::{Path, PathBuf};

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("..")
}

#[test]
fn generated_files_are_in_sync() {
    let bless = std::env::var_os("SPECTRA_BLESS").is_some();
    let files = spectra_contracts_gen::files();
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
    for dir in spectra_contracts_gen::DIRS {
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

fn mentions(dir: &Path, needle: &str, out: &mut Vec<String>) {
    for e in std::fs::read_dir(dir).into_iter().flatten().flatten() {
        let p = e.path();
        if p.is_symlink() || p.ends_with("shell/contracts/fakes") {
            continue;
        }
        if p.is_dir() {
            mentions(&p, needle, out);
        } else if p.extension().is_some_and(|x| x == "qml" || x == "js")
            && std::fs::read_to_string(&p).is_ok_and(|t| t.contains(needle))
        {
            out.push(p.display().to_string());
        }
    }
}

/// The fakes stay out of production: only the gallery and probes import them.
#[test]
fn the_shell_and_the_nodes_import_no_fakes() {
    let mut found = Vec::new();
    for dir in ["shell", "nodes"] {
        mentions(&root().join(dir), "contracts/fakes/", &mut found);
    }
    assert!(found.is_empty(), "import fakes: {found:?}");
}

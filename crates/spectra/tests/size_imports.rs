//! File sizes and imports (079): a ratchet. `tools/arch-allow.txt` lists
//! today's exceptions; a new one fails, and so does an entry that is no
//! longer needed (the list may only shrink).
//!
//! - size, hyprland, module-import: the kit's `spectra-lint` (every repo runs it).
//! - crates: a feature crate never depends on another (this repo's own rule).

use std::path::{Path, PathBuf};

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../..")
}

#[test]
fn files_stay_small() {
    let r = root();
    let allow = spectra_lint::allow::Allow::read(&r);
    spectra_lint::assert_clean(spectra_lint::size::check(&r, &allow), "");
}

#[test]
fn qml_imports_keep_their_layers() {
    let r = root();
    let allow = spectra_lint::allow::Allow::read(&r);
    spectra_lint::assert_clean(spectra_lint::imports::check(&r, &allow), "");
}

/// What a crate in crates/ may depend on besides its app's core crate (a
/// `<app>-client` on `<app>-core`); only `spectra` names the feature crates.
const SHARED_CRATES: &[&str] = &[
    "core",
    "rt",
    "macros",
    "secret",
    "accounts",
    "build",
    "servicekit",
    "qsapp",
    "theme-file",
    "lint",
    "fprintd",
    "router",
    "contracts",
    "contracts-test",
];

#[test]
fn feature_crates_never_use_each_other() {
    let mut bad = Vec::new();
    for e in std::fs::read_dir(root().join("crates")).unwrap().flatten() {
        let name = e.file_name().to_string_lossy().to_string();
        let Ok(toml) = std::fs::read_to_string(e.path().join("Cargo.toml")) else {
            continue;
        };
        if name == "spectra" {
            continue;
        }
        for l in toml.lines() {
            let Some((_, rest)) = l.split_once("path = \"") else {
                continue;
            };
            let dep = rest.split('"').next().unwrap_or("");
            let dep = dep.trim_end_matches('/').rsplit('/').next().unwrap_or(dep);
            let own_app = name
                .strip_suffix("-client")
                .is_some_and(|app| dep == format!("{app}-core"));
            // core re-exports the apps' models for `State` (until 079 R7).
            let core_app = name == "core" && dep.ends_with("-core");
            if !SHARED_CRATES.contains(&dep) && !own_app && !core_app {
                bad.push(format!("crates/{name} depends on {dep}"));
            }
        }
    }
    assert!(bad.is_empty(), "\n{}", bad.join("\n"));
}

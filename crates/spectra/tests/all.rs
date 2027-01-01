//! The integration tests as one binary: one link instead of one per
//! file, and their tests run in parallel. Each file in tests/ is a module.

mod daemon;
mod design_api;
mod graph;
mod monitor_options;
mod nix_options;
mod qmldir;
mod reactions;
mod reload;
mod router;
mod scroll_views;
mod server;
mod size_imports;
mod startup;
mod state_cache;
mod state_golden;

/// `autotests = false` (Cargo.toml): a file in tests/ without a `mod` line
/// here would silently never run.
#[test]
fn every_test_file_is_a_module() {
    let dir = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests");
    let all = std::fs::read_to_string(dir.join("all.rs")).unwrap();
    for entry in std::fs::read_dir(&dir).unwrap() {
        let path = entry.unwrap().path();
        let Some(stem) = path.file_stem().and_then(|s| s.to_str()) else {
            continue;
        };
        if path.extension().is_some_and(|e| e == "rs") && stem != "all" {
            assert!(
                all.contains(&format!("\nmod {stem};")),
                "tests/{stem}.rs has no `mod {stem};` in tests/all.rs"
            );
        }
    }
}

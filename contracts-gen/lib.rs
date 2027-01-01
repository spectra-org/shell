//! Every generated file of the contracts, by repo path: the typed QML, the
//! QML fakes and the docs. `tests/generated.rs` checks them;
//! `tools/contracts/gen` (SPECTRA_BLESS=1) writes them. The router needs none
//! of them: it builds each schema from the Rust types.

use std::path::{Path, PathBuf};

use spectra_router::Registry;

pub mod docs;
pub mod fakes;
pub mod graph;
pub mod members;
pub mod qml;
pub mod views;

/// The import module QML nodes outside the shell use (`import
/// Spectra.Contracts`): it re-imports the shell's own folder, so a node gets
/// the shell's types and singletons, not a second copy.
const IMPORT: &str = "module Spectra.Contracts\nimport qs.contracts auto\n";

/// The folders whose every file is generated: anything else in them is stale.
pub const DIRS: &[&str] = &["shell/contracts", "shell/contracts/fakes", "docs/contracts"];

pub fn files() -> Vec<(PathBuf, String)> {
    let all = spectra_contracts::all();
    let mut out = Vec::new();
    for e in &all {
        out.push((
            format!("shell/contracts/{}.qml", e.qml).into(),
            qml::consumer(e),
        ));
        out.push((
            format!("shell/contracts/{}Provider.qml", e.qml).into(),
            qml::provider(e),
        ));
        out.push((
            format!("shell/contracts/fakes/{}.js", e.folder).into(),
            fakes::scenarios(e),
        ));
        out.push((
            format!("docs/contracts/{}.md", e.folder).into(),
            docs::page(e),
        ));
    }
    out.push(("shell/contracts/Config.qml".into(), qml::CONFIG.into()));
    out.push(("shell/contracts/Views.qml".into(), qml::VIEWS.into()));
    out.push(("shell/contracts/qmldir".into(), qml::qmldir(&all)));
    out.push(("shell/contracts/fakes/all.js".into(), fakes::index(&all)));
    out.push((
        "shell/contracts/import/Spectra/Contracts/qmldir".into(),
        IMPORT.into(),
    ));
    out.push(("docs/contracts/README.md".into(), docs::index(&all)));
    let repo = Path::new(env!("CARGO_MANIFEST_DIR")).join("..");
    let registry = Registry::load(&[repo.join("nodes")]);
    out.push(("docs/contracts/graph.md".into(), graph::page(&registry)));
    let overrides = spectra_contracts_check::overrides::list(&repo.join("shell/designs"));
    out.push((
        "shell/contracts/views.js".into(),
        views::shipped(&registry, &overrides),
    ));
    out
}

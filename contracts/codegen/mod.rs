//! Every generated file of the contracts, by repo path: their JSON Schema,
//! the typed QML and the docs. `tests/generated.rs` checks them;
//! `tools/contracts/gen` (SPECTRA_BLESS=1) writes them.

use std::path::{Path, PathBuf};

use spectra_router::Registry;

use crate::Entry;

pub mod docs;
pub mod graph;
pub mod qml;

/// `contracts/<name>/schema.json`: what the router validates against.
pub fn schema(e: &Entry) -> String {
    let v = serde_json::json!({
        "id": e.spec.id.to_string(),
        "kind": e.spec.kind,
        "about": e.about,
        "state": e.spec.state,
        "command": e.spec.command,
        "event": e.spec.event,
    });
    let mut s = serde_json::to_string_pretty(&v).expect("json");
    s.push('\n');
    s
}

/// The import module QML nodes outside the shell use (`import
/// Spectra.Contracts`): it re-imports the shell's own folder, so a node gets
/// the shell's types and singletons, not a second copy.
const IMPORT: &str = "module Spectra.Contracts\nimport qs.contracts auto\n";

pub fn files() -> Vec<(PathBuf, String)> {
    let all = crate::all();
    let mut out = Vec::new();
    for e in &all {
        out.push((
            format!("contracts/{}/schema.json", e.folder).into(),
            schema(e),
        ));
        out.push((
            format!("shell/contracts/{}.qml", e.qml).into(),
            qml::consumer(e),
        ));
        out.push((
            format!("shell/contracts/{}Provider.qml", e.qml).into(),
            qml::provider(e),
        ));
        out.push((
            format!("docs/contracts/{}.md", e.folder).into(),
            docs::page(e),
        ));
    }
    out.push(("shell/contracts/Config.qml".into(), qml::CONFIG.into()));
    out.push(("shell/contracts/qmldir".into(), qml::qmldir(&all)));
    out.push((
        "shell/contracts/import/Spectra/Contracts/qmldir".into(),
        IMPORT.into(),
    ));
    out.push(("docs/contracts/README.md".into(), docs::index(&all)));
    let nodes = Path::new(env!("CARGO_MANIFEST_DIR")).join("../nodes");
    out.push((
        "docs/contracts/graph.md".into(),
        graph::page(&Registry::load(&[nodes])),
    ));
    out
}

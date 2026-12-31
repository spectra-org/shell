//! The graph check (196): the shipped node.toml files make a sound graph
//! (no cycle, no unknown contract, every need provided, every daemon node
//! linked), and no node's QML uses a contract it does not declare.

use std::path::{Path, PathBuf};

use spectra_router::Registry;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../..")
}

fn qml_files(dir: &Path, skip: &Path, out: &mut Vec<PathBuf>) {
    for entry in std::fs::read_dir(dir).unwrap().flatten() {
        let path = entry.path();
        if path == skip {
            continue;
        }
        if path.is_dir() {
            qml_files(&path, skip, out);
        } else if path.extension().is_some_and(|e| e == "qml") {
            out.push(path);
        }
    }
}

#[test]
fn the_shipped_graph_is_sound() {
    let registry = Registry::load(&[repo().join("nodes")]);
    assert!(!registry.nodes.is_empty());
    let linked: Vec<String> = spectra::nodes::factories(&spectra_core::bus::Bus::new())
        .into_keys()
        .collect();
    let mut problems = spectra_router::plan::problems(&registry, spectra::nodes::specs(), &linked);
    let entries = spectra_contracts::all();
    for node in registry.nodes.values() {
        // The shell's own modules are the node "shell".
        let dir = if node.name == "shell" {
            repo().join("shell")
        } else {
            node.dir.clone()
        };
        let mut files = Vec::new();
        qml_files(&dir, &repo().join("shell/contracts"), &mut files);
        for f in files {
            // A link into another repo that is not checked out has no text.
            let Ok(text) = std::fs::read_to_string(&f) else {
                continue;
            };
            let name = f.strip_prefix(&dir).unwrap().display().to_string();
            problems.extend(spectra_contracts::uses::problems(
                node, &entries, &name, &text,
            ));
        }
    }
    assert!(problems.is_empty(), "{problems:#?}");
}

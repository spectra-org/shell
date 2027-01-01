//! The graph check (196): the shipped node.toml files make a sound graph
//! (no cycle, no unknown contract, every need provided, every daemon node
//! linked), and no node's QML uses a contract it does not declare.

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use spectra_contracts_check::design;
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
            problems.extend(spectra_contracts_check::uses::problems(
                node, &entries, &name, &text,
            ));
        }
    }
    assert!(problems.is_empty(), "{problems:#?}");
}

/// The QML type names in `dir` (not below it).
fn type_names(dir: &Path) -> BTreeSet<String> {
    std::fs::read_dir(dir)
        .unwrap()
        .flatten()
        .filter_map(|e| {
            let p = e.path();
            (p.extension()? == "qml").then(|| p.file_stem()?.to_str().map(String::from))?
        })
        .collect()
}

fn design_rules() -> design::Rules {
    let text = std::fs::read_to_string(repo().join("shell/designs/design@1.toml")).unwrap();
    let api: design::Api = toml::from_str(&text).unwrap();
    let minimal = repo().join("shell/designs/minimal");
    let mut extras = BTreeSet::new();
    for d in [
        minimal.clone(),
        minimal.join("blocks"),
        minimal.join("radios"),
        minimal.join("battery"),
        minimal.join("motion"),
        minimal.join("sharing"),
        repo().join("shell/modules/power"),
        repo().join("shell/modules/sharing"),
    ] {
        extras.extend(type_names(&d));
    }
    let mut internals = type_names(&repo().join("shell/core"));
    let listed: BTreeSet<String> = api.tokens.iter().chain(&api.blocks).cloned().collect();
    for t in &listed {
        let found = extras.contains(t) || internals.contains(t);
        assert!(found, "design@1's {t} is neither minimal's nor the shell's");
    }
    extras.retain(|t| !listed.contains(t));
    internals.retain(|t| !listed.contains(t));
    design::Rules {
        api,
        extras: [("minimal".to_string(), extras)].into(),
        internals,
    }
}

/// Every node's views keep to design@1 (198): its types, the node's own
/// files, or the extras the view declares; never the shell's internals.
#[test]
fn views_keep_to_design_1() {
    let registry = Registry::load(&[repo().join("nodes")]);
    let rules = design_rules();
    let mut problems = Vec::new();
    for node in registry.nodes.values().filter(|n| !n.views.is_empty()) {
        let mut paths = Vec::new();
        qml_files(&node.dir, Path::new("/"), &mut paths);
        let files: BTreeMap<String, String> = paths
            .iter()
            .filter_map(|p| {
                let rel = p.strip_prefix(&node.dir).ok()?.display().to_string();
                Some((rel, std::fs::read_to_string(p).ok()?))
            })
            .collect();
        problems.extend(design::problems(node, &files, &rules));
    }
    assert!(problems.is_empty(), "{problems:#?}");
}

/// A design's own views (`designs/<name>/views/<id>.qml`, 198) replace a
/// view that exists and keep to design@1 plus that design's extras.
#[test]
fn design_views_replace_real_views() {
    let registry = Registry::load(&[repo().join("nodes")]);
    let views: BTreeSet<String> = registry
        .nodes
        .values()
        .flat_map(|n| n.views.iter().map(|v| v.id.clone()))
        .collect();
    let rules = design_rules();
    let designs = repo().join("shell/designs");
    let mut problems = Vec::new();
    for (design, ids) in spectra_contracts_check::overrides::list(&designs) {
        for id in ids {
            let p = designs
                .join(&design)
                .join("views")
                .join(format!("{id}.qml"));
            let text = std::fs::read_to_string(p).unwrap();
            problems.extend(spectra_contracts_check::overrides::problems(
                &design, &id, &text, &views, &rules,
            ));
        }
    }
    assert!(problems.is_empty(), "{problems:#?}");
}

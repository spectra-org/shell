//! views@1, the router's own contract (198): every view the node.toml files
//! ship, by id, for the hosts that load them into their slots.

use std::collections::BTreeSet;

use serde_json::{Map, Value, json};

use crate::contract::{ContractId, Kind, Never, Spec, TIMEOUT, schema_of};
use crate::manifest::Registry;

pub fn views_id() -> ContractId {
    ContractId::parse("views@1").expect("valid")
}

/// `views@1`: `{views: {<id>: {node, dir, file, reads, fits, extras, fallback}}}`.
pub fn views_spec() -> Spec {
    Spec {
        id: views_id(),
        kind: Kind::Single,
        scoped: false,
        state: json!({"type": "object"}),
        command: schema_of::<Never>(),
        event: schema_of::<Never>(),
        commands: BTreeSet::new(),
        events: BTreeSet::new(),
        timeout: TIMEOUT,
    }
}

/// The state: each view by id; a second node's view of a taken id is left
/// out (the graph check refuses it). `dir` is the node's folder.
pub fn state(registry: &Registry) -> Value {
    let mut views = Map::new();
    for m in registry.nodes.values() {
        for v in &m.views {
            if views.contains_key(&v.id) {
                continue;
            }
            let fallback = v.fallback.as_ref().map(|f| f.display().to_string());
            views.insert(
                v.id.clone(),
                json!({
                    "node": m.name,
                    "dir": m.dir.display().to_string(),
                    "file": v.file.display().to_string(),
                    "reads": v.reads,
                    "fits": v.fits,
                    "extras": v.extras,
                    "fallback": fallback,
                }),
            );
        }
    }
    json!({ "views": views })
}

/// What the graph check refuses about views: an id two nodes ship, a file
/// (or fallback) that is not in the node's folder.
pub fn problems(registry: &Registry) -> Vec<String> {
    let mut out = Vec::new();
    let mut seen: std::collections::BTreeMap<&str, &str> = Default::default();
    for m in registry.nodes.values() {
        for v in &m.views {
            if let Some(other) = seen.insert(&v.id, &m.name) {
                out.push(format!("{}: view {} is {other}'s already", m.name, v.id));
            }
            for f in std::iter::once(&v.file).chain(&v.fallback) {
                if !m.dir.join(f).is_file() {
                    out.push(format!(
                        "{}: view {}: no file {}",
                        m.name,
                        v.id,
                        f.display()
                    ));
                }
            }
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::manifest::Manifest;

    fn registry(dir: &std::path::Path, nodes: &[(&str, &str)]) -> Registry {
        let mut r = Registry::default();
        for (name, views) in nodes {
            let d = dir.join(name);
            std::fs::create_dir_all(&d).unwrap();
            std::fs::write(d.join("A.qml"), "").unwrap();
            let text = format!("name = \"{name}\"\nprocess = \"none\"\n{views}");
            let m = Manifest::parse(&text, &d).unwrap();
            r.nodes.insert(m.name.clone(), m);
        }
        r
    }

    const A: &str = "[[views]]\nid = \"a\"\nfile = \"A.qml\"\nfits = [\"bar\"]\n";

    #[test]
    fn the_state_names_each_view_once() {
        let t = tempfile::tempdir().unwrap();
        let r = registry(t.path(), &[("one", A), ("two", A)]);
        let s = state(&r);
        let a = &s["views"]["a"];
        assert_eq!(a["node"], "one");
        assert_eq!(a["file"], "A.qml");
        assert_eq!(a["dir"], t.path().join("one").display().to_string());
        assert_eq!(a["fits"], json!(["bar"]));
        assert_eq!(a["fallback"], Value::Null);
        assert_eq!(s["views"].as_object().unwrap().len(), 1);
    }

    #[test]
    fn refuses_taken_ids_and_missing_files() {
        let t = tempfile::tempdir().unwrap();
        let gone =
            "[[views]]\nid = \"b\"\nfile = \"B.qml\"\nfits = [\"bar\"]\nfallback = \"A.qml\"\n";
        let r = registry(t.path(), &[("one", A), ("two", A), ("three", gone)]);
        assert_eq!(
            problems(&r),
            [
                "three: view b: no file B.qml",
                "two: view a is one's already"
            ]
        );
    }
}

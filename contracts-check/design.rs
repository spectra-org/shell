//! The design rule for views (198): a node's view, and the node's own files
//! it uses, are built against design@1 only, unless the view declares a
//! design's extras; never against the shell's internals.

use std::collections::{BTreeMap, BTreeSet};

use spectra_router::Manifest;

/// design@1 as `shell/designs/design@1.toml` lists it.
#[derive(Clone, Debug, Default, serde::Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Api {
    pub version: String,
    pub tokens: Vec<String>,
    pub blocks: Vec<String>,
}

/// What a view may meet besides Qt, Quickshell and the contracts.
pub struct Rules {
    pub api: Api,
    /// Each design's types outside design@1, by design (`minimal`).
    pub extras: BTreeMap<String, BTreeSet<String>>,
    /// The shell's own types a view must never use (`Daemon`, `Router` …).
    pub internals: BTreeSet<String>,
}

impl Rules {
    pub(crate) fn in_api(&self, t: &str) -> bool {
        self.api
            .tokens
            .iter()
            .chain(&self.api.blocks)
            .any(|a| a == t)
    }

    pub(crate) fn design_of(&self, t: &str) -> Option<&str> {
        self.extras
            .iter()
            .find(|(_, types)| types.contains(t))
            .map(|(d, _)| d.as_str())
    }
}

/// The module a design's extras are imported from (`Spectra.Design.Minimal`).
pub fn extras_module(design: &str) -> String {
    let mut c = design.chars();
    let cap: String = c
        .next()
        .map(|f| f.to_ascii_uppercase().to_string() + c.as_str())
        .unwrap_or_default();
    format!("Spectra.Design.{cap}")
}

fn code(text: &str) -> impl Iterator<Item = &str> {
    text.lines().filter(|l| !l.trim_start().starts_with("//"))
}

/// The capitalised names `text` uses as a type (`Name {`) or a singleton
/// (`Name.x`), unqualified; inline components are its own.
pub(crate) fn types(text: &str) -> BTreeSet<String> {
    let mut out = BTreeSet::new();
    let mut inline = BTreeSet::new();
    for line in code(text) {
        let t = line.trim_start();
        if t.starts_with("import ") {
            continue;
        }
        if let Some(rest) = t.strip_prefix("component ") {
            inline.insert(rest.split([':', ' ']).next().unwrap_or("").to_string());
        }
        let b = line.as_bytes();
        let mut i = 0;
        while i < b.len() {
            let start = i;
            if b[i].is_ascii_alphanumeric() || b[i] == b'_' {
                while i < b.len() && (b[i].is_ascii_alphanumeric() || b[i] == b'_') {
                    i += 1;
                }
                let word = &line[start..i];
                let qualified = start > 0 && b[start - 1] == b'.';
                let next = line[i..].trim_start().chars().next();
                if !qualified
                    && word.starts_with(|c: char| c.is_ascii_uppercase())
                    && matches!(next, Some('{') | Some('.'))
                {
                    out.insert(word.to_string());
                }
            } else {
                i += 1;
            }
        }
    }
    out.retain(|t| !inline.contains(t));
    out
}

pub(crate) fn imports(text: &str) -> Vec<&str> {
    code(text)
        .filter_map(|l| l.trim_start().strip_prefix("import "))
        .map(|r| r.split_whitespace().next().unwrap_or(""))
        .collect()
}

/// Every problem of `node`'s views. `files`: its QML files by path relative
/// to its folder.
pub fn problems(node: &Manifest, files: &BTreeMap<String, String>, rules: &Rules) -> Vec<String> {
    let own: BTreeMap<String, &String> = files
        .keys()
        .map(|f| {
            let stem = f.rsplit('/').next().unwrap_or(f).trim_end_matches(".qml");
            (stem.to_string(), f)
        })
        .collect();
    let mut out = Vec::new();
    for v in &node.views {
        let entries = std::iter::once((&v.file, false)).chain(v.fallback.iter().map(|f| (f, true)));
        for (entry, fallback) in entries {
            let allowed: &[String] = if fallback { &[] } else { &v.extras };
            let mut todo = vec![entry.display().to_string()];
            let mut seen = BTreeSet::new();
            while let Some(f) = todo.pop() {
                if !seen.insert(f.clone()) {
                    continue;
                }
                let Some(text) = files.get(&f) else { continue };
                let at = format!("{}: view {} ({f})", node.name, v.id);
                let imported = imports(text);
                for i in &imported {
                    if i.starts_with("\"../") || i.starts_with("\"/") || i.starts_with("qs.") {
                        out.push(format!("{at} imports {i}: views import Spectra.* only"));
                    }
                }
                for t in types(text) {
                    if let Some(o) = own.get(&t) {
                        todo.push(o.to_string());
                    } else if rules.in_api(&t) {
                    } else if rules.internals.contains(&t) {
                        out.push(format!("{at} uses {t}, a shell internal"));
                    } else if let Some(d) = rules.design_of(&t) {
                        if !allowed.iter().any(|a| a == d) {
                            out.push(format!(
                                "{at} uses {t}, a {d} extra: declare extras = [\"{d}\"]{}",
                                if fallback {
                                    " (a fallback uses none)"
                                } else {
                                    ""
                                }
                            ));
                        } else if !imported.contains(&extras_module(d).as_str()) {
                            out.push(format!(
                                "{at} uses {t} without importing {}",
                                extras_module(d)
                            ));
                        }
                    }
                }
            }
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::Path;

    fn rules() -> Rules {
        Rules {
            api: Api {
                version: "1.0".into(),
                tokens: vec!["Look".into(), "Theme".into()],
                blocks: vec!["Label".into()],
            },
            extras: [("minimal".to_string(), ["NetItem".to_string()].into())].into(),
            internals: ["Daemon".to_string()].into(),
        }
    }

    fn node(extras: &str, fallback: &str) -> Manifest {
        let text = format!(
            "name = \"n\"\nprocess = \"none\"\n[[views]]\nid = \"v\"\nfile = \"V.qml\"\nfits = [\"bar\"]\nextras = [{extras}]\n{fallback}"
        );
        Manifest::parse(&text, Path::new("/n")).unwrap()
    }

    fn files(list: &[(&str, &str)]) -> BTreeMap<String, String> {
        list.iter()
            .map(|(a, b)| (a.to_string(), b.to_string()))
            .collect()
    }

    #[test]
    fn api_types_and_own_files_pass() {
        let f = files(&[
            (
                "V.qml",
                "import QtQuick\nimport Spectra.Design\nItem {\n  Row { }\n  Label { color: Theme.primary; x: Look.space.sm }\n  component Line: Item {}\n  Line {}\n}",
            ),
            ("Row.qml", "Label {}"),
        ]);
        assert!(problems(&node("", ""), &f, &rules()).is_empty());
    }

    #[test]
    fn extras_need_declaring_and_importing() {
        let uses = files(&[
            ("V.qml", "import Spectra.Design\nItem {\n  Row {}\n}"),
            ("Row.qml", "NetItem {}"),
        ]);
        assert_eq!(
            problems(&node("", ""), &uses, &rules()),
            ["n: view v (Row.qml) uses NetItem, a minimal extra: declare extras = [\"minimal\"]"]
        );
        assert_eq!(
            problems(&node("\"minimal\"", ""), &uses, &rules()),
            ["n: view v (Row.qml) uses NetItem without importing Spectra.Design.Minimal"]
        );
        let ok = files(&[
            ("V.qml", "import Spectra.Design.Minimal\nNetItem {}"),
            ("F.qml", "Label {}"),
        ]);
        assert!(problems(&node("\"minimal\"", "fallback = \"F.qml\""), &ok, &rules()).is_empty());
        let bad = files(&[
            ("V.qml", "import Spectra.Design.Minimal\nNetItem {}"),
            ("F.qml", "NetItem {}"),
        ]);
        assert_eq!(
            problems(&node("\"minimal\"", "fallback = \"F.qml\""), &bad, &rules()),
            [
                "n: view v (F.qml) uses NetItem, a minimal extra: declare extras = [\"minimal\"] (a fallback uses none)"
            ]
        );
    }

    #[test]
    fn internals_and_shell_imports_are_refused() {
        let f = files(&[(
            "V.qml",
            "import \"../../shell/core\"\n// Daemon.x\nItem { x: Daemon.state; y: C.Daemon.y }",
        )]);
        assert_eq!(
            problems(&node("", ""), &f, &rules()),
            [
                "n: view v (V.qml) imports \"../../shell/core\": views import Spectra.* only",
                "n: view v (V.qml) uses Daemon, a shell internal"
            ]
        );
    }
}

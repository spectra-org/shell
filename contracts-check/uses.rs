//! What a node's QML asks of the router, as far as its text says: each
//! consumer object (`Network {`) needs its contract, each provider object
//! (`NetworkProvider {`) provides it. A node's own visuals (its popout, run
//! in the bar as the shell) may read the contracts it provides.

use spectra_router::Manifest;

use spectra_contracts::Entry;

/// `line` creates an object of type `ty` (plain or qualified).
fn creates(line: &str, ty: &str) -> bool {
    line.match_indices(ty).any(|(at, _)| {
        let before = line[..at].chars().next_back();
        let joined = before.is_some_and(|c| c.is_alphanumeric() || c == '_');
        !joined && line[at + ty.len()..].trim_start().starts_with('{')
    })
}

/// The contracts `text` uses that `node` does not declare.
pub fn problems(node: &Manifest, entries: &[Entry], file: &str, text: &str) -> Vec<String> {
    let mut out = Vec::new();
    for e in entries {
        let provider = format!("{}Provider", e.qml);
        let code = || text.lines().filter(|l| !l.trim_start().starts_with("//"));
        let declared = node.needs.contains(&e.spec.id) || node.provides.contains(&e.spec.id);
        if code().any(|l| creates(l, e.qml)) && !declared {
            out.push(format!(
                "{}: {file} uses {} without needing {}",
                node.name, e.qml, e.spec.id
            ));
        }
        if code().any(|l| creates(l, &provider)) && !node.provides.contains(&e.spec.id) {
            out.push(format!(
                "{}: {file} has a {provider} without providing {}",
                node.name, e.spec.id
            ));
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::Path;

    #[test]
    fn undeclared_uses() {
        let node = Manifest::parse(
            "name = \"x\"\nprocess = \"qs\"\nneeds = [\"radios@1\"]",
            Path::new("/"),
        )
        .unwrap();
        let all = spectra_contracts::all();
        let ok = "Radios {\n}\nNetworking { }\nMyNetwork {}\n// Network {}\nRadios.airplane";
        assert!(problems(&node, &all, "a.qml", ok).is_empty());
        assert_eq!(
            problems(
                &node,
                &all,
                "a.qml",
                "readonly property var n: C.Network {}"
            ),
            ["x: a.qml uses Network without needing network@1"]
        );
        assert_eq!(
            problems(&node, &all, "a.qml", "NetworkProvider {"),
            ["x: a.qml has a NetworkProvider without providing network@1"]
        );
    }
}

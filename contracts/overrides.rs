//! A design's own views (198): `designs/<name>/views/<id>.qml` replaces the
//! view `<id>` under that design. The view host finds them in the list the
//! generator writes (`shell/contracts/views.js`, `overrides`).

use std::collections::{BTreeMap, BTreeSet};
use std::path::Path;

use crate::design::{Rules, extras_module, imports, types};

/// Each design's replaced view ids, from `designs/*/views/*.qml`.
pub fn list(designs: &Path) -> BTreeMap<String, Vec<String>> {
    let mut out = BTreeMap::new();
    let Ok(dirs) = std::fs::read_dir(designs) else {
        return out;
    };
    for d in dirs.flatten().filter(|d| d.path().join("views").is_dir()) {
        let Some(name) = d.file_name().to_str().map(String::from) else {
            continue;
        };
        let mut ids: Vec<String> = std::fs::read_dir(d.path().join("views"))
            .into_iter()
            .flatten()
            .flatten()
            .filter_map(|e| {
                let p = e.path();
                (p.extension()? == "qml").then(|| p.file_stem()?.to_str().map(String::from))?
            })
            .collect();
        ids.sort();
        out.insert(name, ids);
    }
    out
}

/// The problems of `design`'s view `id` (its file's `text`): it replaces a
/// view that exists, takes the host's `cfg` and `popouts`, imports Spectra.*
/// only, and uses design@1, its own design's extras (imported) and never
/// the shell's internals or another design's extras.
pub fn problems(
    design: &str,
    id: &str,
    text: &str,
    views: &BTreeSet<String>,
    rules: &Rules,
) -> Vec<String> {
    let at = format!("designs/{design}/views/{id}.qml");
    let mut out = Vec::new();
    if !views.contains(id) {
        out.push(format!("{at}: no view {id:?} to replace"));
    }
    for p in ["cfg", "popouts"] {
        if !text.contains(&format!("property var {p}")) {
            out.push(format!(
                "{at}: declares no `property var {p}` (the host sets it)"
            ));
        }
    }
    let imported = imports(text);
    for i in &imported {
        if i.starts_with('"') || i.starts_with("qs.") {
            out.push(format!("{at} imports {i}: views import Spectra.* only"));
        }
    }
    for t in types(text) {
        if rules.in_api(&t) {
        } else if rules.internals.contains(&t) {
            out.push(format!("{at} uses {t}, a shell internal"));
        } else if let Some(d) = rules.design_of(&t) {
            if d != design {
                out.push(format!("{at} uses {t}, a {d} extra"));
            } else if !imported.contains(&extras_module(d).as_str()) {
                out.push(format!(
                    "{at} uses {t} without importing {}",
                    extras_module(d)
                ));
            }
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::design::Api;

    fn rules() -> Rules {
        Rules {
            api: Api {
                version: "1.0".into(),
                tokens: vec!["Look".into()],
                blocks: vec!["Label".into()],
            },
            extras: [
                ("minimal".to_string(), ["NetItem".to_string()].into()),
                ("lcars".to_string(), ["Elbow".to_string()].into()),
            ]
            .into(),
            internals: ["Daemon".to_string()].into(),
        }
    }

    /// A temp dir, removed when dropped.
    struct Tmp(std::path::PathBuf);
    impl Drop for Tmp {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    const HEAD: &str =
        "import Spectra.Design\nItem {\n  property var cfg\n  property var popouts\n";

    #[test]
    fn lists_each_designs_views() {
        let dir =
            Tmp(std::env::temp_dir().join(format!("spectra-overrides-{}", std::process::id())));
        std::fs::create_dir_all(dir.0.join("minimal/views")).unwrap();
        std::fs::create_dir_all(dir.0.join("lcars")).unwrap();
        std::fs::write(dir.0.join("minimal/views/clock.qml"), "").unwrap();
        std::fs::write(dir.0.join("minimal/views/notes.txt"), "").unwrap();
        let l = list(&dir.0);
        assert_eq!(l["minimal"], ["clock"]);
        assert!(!l.contains_key("lcars"), "no views folder");
    }

    #[test]
    fn a_replacement_keeps_to_the_rules() {
        let views: BTreeSet<String> = ["clock".to_string()].into();
        let ok = format!("{HEAD}  Label {{ x: Look.space.sm }}\n}}");
        assert!(problems("minimal", "clock", &ok, &views, &rules()).is_empty());
        let own = format!("import Spectra.Design.Minimal\n{HEAD}  NetItem {{}}\n}}");
        assert!(problems("minimal", "clock", &own, &views, &rules()).is_empty());
        assert_eq!(
            problems(
                "minimal",
                "nope",
                "import \"../blocks\"\nItem { Daemon.x; Elbow {} }",
                &views,
                &rules()
            ),
            [
                "designs/minimal/views/nope.qml: no view \"nope\" to replace",
                "designs/minimal/views/nope.qml: declares no `property var cfg` (the host sets it)",
                "designs/minimal/views/nope.qml: declares no `property var popouts` (the host sets it)",
                "designs/minimal/views/nope.qml imports \"../blocks\": views import Spectra.* only",
                "designs/minimal/views/nope.qml uses Daemon, a shell internal",
                "designs/minimal/views/nope.qml uses Elbow, a lcars extra",
            ]
        );
    }
}

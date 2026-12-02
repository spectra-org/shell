//! The user's own modes and rules (127, you): `rules.d/*.toml` beside the
//! config file, not managed by Home Manager, same format as the config's
//! `[modes.<name>]` and `[[rules]]`. What the config defines is locked: a
//! user file cannot redefine a config mode or rule of the same name.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use serde::Deserialize;
use spectra_core::model::Mode;

use crate::model::{ModeDef, Raw, Rule};

#[derive(Clone, Debug, Default, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct UserFile {
    pub modes: BTreeMap<Mode, Raw<ModeDef>>,
    pub rules: Vec<Raw<Rule>>,
}

/// `SPECTRA_RULES_DIR`, else `rules.d` beside `config`.
pub fn dir(config: &Path) -> PathBuf {
    match std::env::var_os("SPECTRA_RULES_DIR").filter(|d| !d.is_empty()) {
        Some(d) => d.into(),
        None => config.parent().unwrap_or(Path::new(".")).join("rules.d"),
    }
}

/// The `*.toml` files in `dir`, by name.
fn files(dir: &Path) -> Vec<PathBuf> {
    let mut out: Vec<PathBuf> = std::fs::read_dir(dir)
        .into_iter()
        .flatten()
        .flatten()
        .map(|e| e.path())
        .filter(|p| p.extension().is_some_and(|e| e == "toml") && p.is_file())
        .collect();
    out.sort();
    out
}

/// Every file in `dir` (path, contents); a file that does not parse is a
/// warning and left out (094).
pub fn load(dir: &Path) -> (Vec<(String, UserFile)>, Vec<String>) {
    let mut ok = Vec::new();
    let mut warnings = Vec::new();
    for p in files(dir) {
        let shown = p.display().to_string();
        match std::fs::read_to_string(&p)
            .map_err(|e| e.to_string())
            .and_then(|t| toml::from_str::<UserFile>(&t).map_err(|e| e.to_string()))
        {
            Ok(f) => ok.push((shown, f)),
            Err(e) => warnings.push(format!("{shown}: {e}; left out")),
        }
    }
    (ok, warnings)
}

/// What the folder holds now (names and contents), to see a change.
pub fn fingerprint(dir: &Path) -> String {
    files(dir)
        .iter()
        .map(|p| {
            let t = std::fs::read_to_string(p).unwrap_or_default();
            format!("{}\0{t}\0", p.display())
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn loads_the_toml_files_by_name_and_warns_on_a_bad_one() {
        let d = tempfile::tempdir().unwrap();
        std::fs::write(
            d.path().join("b.toml"),
            "[[rules]]\nname = \"x\"\non = \"daemon.start\"\nthen = []",
        )
        .unwrap();
        std::fs::write(d.path().join("a.toml"), "[modes.focus]\npriority = 5").unwrap();
        std::fs::write(d.path().join("c.toml"), "nope = 1").unwrap();
        std::fs::write(d.path().join("notes.txt"), "ignored").unwrap();
        let (files, w) = load(d.path());
        assert_eq!(files.len(), 2);
        assert!(files[0].0.ends_with("a.toml"));
        assert!(files[0].1.modes.contains_key(&Mode::User("focus".into())));
        assert_eq!(files[1].1.rules.len(), 1);
        assert!(
            w[0].contains("c.toml") && w[0].contains("left out"),
            "{w:?}"
        );
        let before = fingerprint(d.path());
        std::fs::write(d.path().join("a.toml"), "[modes.focus]\npriority = 6").unwrap();
        assert_ne!(fingerprint(d.path()), before);
        assert!(load(&d.path().join("missing")).0.is_empty());
    }
}

//! The import guardrail (184): a QML plugin may not import the shell's
//! private data sources (window titles, media, notifications, files and
//! processes), the shell's own modules (`qs.…`) or a path outside its
//! folder. Run at load and by the Nix check (`spectra plugin check`).
//! A guardrail against accidents, not a sandbox (`Qt.createQmlObject`
//! gets round it).

use std::path::{Component, Path, PathBuf};

/// Modules a plugin may not import (and their submodules).
pub const REFUSED: &[&str] = &[
    "Quickshell.Hyprland",
    "Quickshell.Services.Mpris",
    "Quickshell.Services.Notifications",
    "Quickshell.Io",
    "qs",
];

/// Files past this size or count are not read (a plugin is small).
const MAX_FILE: u64 = 1024 * 1024;
const MAX_FILES: usize = 500;

/// One refused import.
#[derive(Clone, Debug, PartialEq)]
pub struct Finding {
    /// Relative to the plugin folder.
    pub file: String,
    pub line: usize,
    pub import: String,
}

impl std::fmt::Display for Finding {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{}:{}: imports {}", self.file, self.line, self.import)
    }
}

fn refused_module(m: &str) -> bool {
    REFUSED
        .iter()
        .any(|r| m == *r || m.strip_prefix(r).is_some_and(|t| t.starts_with('.')))
}

/// `import "<path>"` from a file in `dir` (relative to the plugin root
/// `root`) leaves the folder, or is absolute.
fn outside(path: &str, dir: &Path) -> bool {
    if path.starts_with('/') || path.contains(':') {
        return true;
    }
    let mut at: Vec<Component> = dir.components().collect();
    for c in Path::new(path).components() {
        match c {
            Component::ParentDir => {
                if at.pop().is_none() {
                    return true;
                }
            }
            Component::Normal(_) => at.push(c),
            _ => {}
        }
    }
    false
}

/// The refused imports in one file's text; `rel` its path in the folder.
pub fn check_text(text: &str, rel: &Path) -> Vec<Finding> {
    let dir = rel.parent().unwrap_or(Path::new(""));
    let mut out = Vec::new();
    for (i, l) in text.lines().enumerate() {
        let l = l.trim();
        let Some(rest) = l
            .strip_prefix("import ")
            .or_else(|| l.strip_prefix(".import "))
        else {
            continue;
        };
        let target = rest
            .split_whitespace()
            .next()
            .unwrap_or("")
            .trim_end_matches(';');
        let bad = match target.strip_prefix('"') {
            Some(p) => outside(p.trim_end_matches('"'), dir),
            None => refused_module(target),
        };
        if bad {
            out.push(Finding {
                file: rel.display().to_string(),
                line: i + 1,
                import: target.to_string(),
            });
        }
    }
    out
}

fn sources(root: &Path, rel: &Path, out: &mut Vec<PathBuf>) {
    let Ok(rd) = std::fs::read_dir(root.join(rel)) else {
        return;
    };
    let mut es: Vec<_> = rd.flatten().collect();
    es.sort_by_key(|e| e.file_name());
    for e in es {
        if out.len() >= MAX_FILES {
            return;
        }
        let r = rel.join(e.file_name());
        // Never follows a directory link (a loop, or out of the folder).
        let Ok(t) = e.file_type() else { continue };
        if t.is_dir() {
            sources(root, &r, out);
        } else if r
            .extension()
            .is_some_and(|x| x == "qml" || x == "js" || x == "mjs")
        {
            out.push(r);
        }
    }
}

/// Every refused import in the folder's `.qml` and `.js` files.
pub fn check(root: &Path) -> Vec<Finding> {
    let mut files = Vec::new();
    sources(root, Path::new(""), &mut files);
    let mut out = Vec::new();
    for rel in files {
        let p = root.join(&rel);
        if std::fs::metadata(&p).is_ok_and(|m| m.len() > MAX_FILE) {
            continue;
        }
        if let Ok(text) = std::fs::read_to_string(&p) {
            out.extend(check_text(&text, &rel));
        }
    }
    out
}

/// Settings' reason for a refusal: the first finding, and how many more.
pub fn reason(found: &[Finding]) -> String {
    match found {
        [] => String::new(),
        [one] => format!("refused: {one} (unsafe_imports = true allows it)"),
        [one, rest @ ..] => format!(
            "refused: {one} and {} more (unsafe_imports = true allows it)",
            rest.len()
        ),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn found(text: &str) -> Vec<String> {
        check_text(text, Path::new("sub/Bar.qml"))
            .into_iter()
            .map(|f| f.import)
            .collect()
    }

    #[test]
    fn refuses_the_private_modules() {
        let text = "import QtQuick\nimport Quickshell\nimport Quickshell.Io\n\
                    import Quickshell.Hyprland as H\n  import Quickshell.Services.Mpris 1.0\n\
                    import Quickshell.Services.Notifications\nimport Quickshell.Hyprland._Ipc\n\
                    import Quickshell.Services.UPower\nimport Spectra\nimport qs.modules.bar\n\
                    import Quickshell.IoX\n";
        assert_eq!(
            found(text),
            [
                "Quickshell.Io",
                "Quickshell.Hyprland",
                "Quickshell.Services.Mpris",
                "Quickshell.Services.Notifications",
                "Quickshell.Hyprland._Ipc",
                "qs.modules.bar"
            ]
        );
        let f = &check_text(
            "import QtQuick\nimport Quickshell.Io\n",
            Path::new("Bar.qml"),
        )[0];
        assert_eq!(f.to_string(), "Bar.qml:2: imports Quickshell.Io");
    }

    #[test]
    fn refuses_paths_outside_the_folder() {
        assert_eq!(
            found("import \"..\"\nimport \"../x\"\nimport \"shared\"\n"),
            [] as [&str; 0]
        );
        assert_eq!(
            found("import \"../..\"\nimport \"/nix/store/x\"\nimport \"file:///a\"\n"),
            ["\"../..\"", "\"/nix/store/x\"", "\"file:///a\""]
        );
        assert_eq!(
            found(".import Quickshell.Io 0.0 as Io\n"),
            ["Quickshell.Io"]
        );
    }

    #[test]
    fn checks_a_folder() {
        let d = tempfile::tempdir().unwrap();
        std::fs::create_dir(d.path().join("lib")).unwrap();
        std::fs::write(d.path().join("Bar.qml"), "import QtQuick\nItem {}\n").unwrap();
        std::fs::write(
            d.path().join("lib/util.js"),
            ".pragma library\n.import Quickshell.Io 0.0 as Io\n",
        )
        .unwrap();
        std::fs::write(d.path().join("notes.txt"), "import Quickshell.Io\n").unwrap();
        let f = check(d.path());
        assert_eq!(f.len(), 1);
        assert_eq!(f[0].file, "lib/util.js");
        assert_eq!(
            reason(&f),
            "refused: lib/util.js:2: imports Quickshell.Io (unsafe_imports = true allows it)"
        );
    }
}

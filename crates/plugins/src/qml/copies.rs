//! A restarted QML plugin loads from a fresh copy of its folder: the QML
//! engine keeps every file it compiled by its URL, so a slot loaded again
//! from the same folder would still use its helpers' (`Glyph.qml`, a
//! singleton) old code.

use std::path::{Path, PathBuf};

use spectra_core::model::QmlPlugin;

/// Copies the plugin's folder to `<copies>/<name>/<rev>` (dropping the
/// earlier copies) and points its slots there; `view.dir` stays the source.
pub fn fresh(view: &mut QmlPlugin, name: &str, copies: &Path) -> std::io::Result<()> {
    let root = copies.join(name);
    if root.exists() {
        std::fs::remove_dir_all(&root)?;
    }
    let to = root.join(view.rev.to_string());
    let from = PathBuf::from(&view.dir);
    copy_dir(&from, &to)?;
    for file in view.slots.values_mut() {
        if let Ok(rel) = Path::new(file.as_str()).strip_prefix(&from) {
            *file = to.join(rel).display().to_string();
        }
    }
    Ok(())
}

/// Every file but `.git`; links are copied as what they point to.
fn copy_dir(from: &Path, to: &Path) -> std::io::Result<()> {
    std::fs::create_dir_all(to)?;
    for e in std::fs::read_dir(from)? {
        let e = e?;
        if e.file_name() == ".git" {
            continue;
        }
        let (src, dst) = (e.path(), to.join(e.file_name()));
        if std::fs::metadata(&src)?.is_dir() {
            copy_dir(&src, &dst)?;
        } else {
            std::fs::copy(&src, &dst)?;
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_restart_loads_a_fresh_copy() {
        let d = tempfile::tempdir().unwrap();
        let src = d.path().join("ws");
        std::fs::create_dir_all(src.join("parts/.git")).unwrap();
        std::fs::write(src.join("Bar.qml"), "Item {}").unwrap();
        std::fs::write(src.join("parts/Glyph.qml"), "Text {}").unwrap();
        let mut view = QmlPlugin {
            dir: src.display().to_string(),
            slots: [("bar".to_string(), src.join("Bar.qml").display().to_string())].into(),
            rev: 1,
            ..Default::default()
        };
        let copies = d.path().join("copies");
        fresh(&mut view, "ws", &copies).unwrap();
        let bar = copies.join("ws/1/Bar.qml");
        assert_eq!(view.slots["bar"], bar.display().to_string());
        assert!(copies.join("ws/1/parts/Glyph.qml").is_file());
        assert!(!copies.join("ws/1/parts/.git").exists());
        assert_eq!(view.dir, src.display().to_string());

        std::fs::write(src.join("parts/Glyph.qml"), "Text { text: \"new\" }").unwrap();
        view.rev = 2;
        fresh(&mut view, "ws", &copies).unwrap();
        let glyph = std::fs::read_to_string(copies.join("ws/2/parts/Glyph.qml")).unwrap();
        assert!(glyph.contains("new"));
        assert!(!copies.join("ws/1").exists(), "the older copy is gone");
    }
}

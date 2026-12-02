//! Image scan of the wallpaper dir.

use std::path::Path;

use spectra_core::model::{WallpaperItem, WallpaperList};

pub fn scan(dir: &Path, private: &[String]) -> WallpaperList {
    let mut rels = Vec::new();
    walk(dir, "", &mut rels);
    rels.sort();
    let items = rels
        .into_iter()
        .map(|rel| WallpaperItem {
            path: dir.join(&rel).to_string_lossy().into_owned(),
            private: private.iter().any(|p| Path::new(&rel).starts_with(p)),
            thumb: None,
            rel,
        })
        .collect();
    WallpaperList {
        dir: dir.to_string_lossy().into_owned(),
        items,
        ..Default::default()
    }
}

fn is_image(p: &Path) -> bool {
    p.extension().and_then(|e| e.to_str()).is_some_and(|e| {
        matches!(
            e.to_ascii_lowercase().as_str(),
            "jpg" | "jpeg" | "png" | "webp"
        )
    })
}

fn walk(dir: &Path, rel: &str, out: &mut Vec<String>) {
    let Ok(rd) = std::fs::read_dir(dir) else {
        return;
    };
    for e in rd.flatten() {
        let Ok(ft) = e.file_type() else { continue };
        let name = e.file_name().to_string_lossy().into_owned();
        let r = if rel.is_empty() {
            name
        } else {
            format!("{rel}/{name}")
        };
        if ft.is_symlink() {
            // Symlinked dirs are not followed; a symlinked image file is kept.
            if e.path().is_file() && is_image(&e.path()) {
                out.push(r);
            }
        } else if ft.is_dir() {
            walk(&e.path(), &r, out);
        } else if ft.is_file() && is_image(&e.path()) {
            out.push(r);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    #[test]
    fn scan_finds_images_recursively() {
        let t = tempfile::tempdir().unwrap();
        for f in ["a.JPG", "sub/b.png", "c.txt", "nsfw/d.webp", "nsfwx/e.jpg"] {
            let p = t.path().join(f);
            fs::create_dir_all(p.parent().unwrap()).unwrap();
            fs::write(p, "x").unwrap();
        }
        let l = scan(t.path(), &["nsfw".to_string()]);
        let got: Vec<_> = l
            .items
            .iter()
            .map(|i| (i.rel.as_str(), i.private))
            .collect();
        assert_eq!(
            got,
            vec![
                ("a.JPG", false),
                ("nsfw/d.webp", true),
                ("nsfwx/e.jpg", false),
                ("sub/b.png", false)
            ]
        );
        assert_eq!(l.dir, t.path().to_string_lossy());
        assert_eq!(l.items[0].path, t.path().join("a.JPG").to_string_lossy());
    }

    #[test]
    fn scan_missing_dir_empty() {
        let l = scan(Path::new("/nonexistent/spectra-wp"), &[]);
        assert!(l.items.is_empty());
    }

    #[cfg(unix)]
    #[test]
    fn scan_skips_symlinked_dirs() {
        let t = tempfile::tempdir().unwrap();
        let real = tempfile::tempdir().unwrap();
        fs::write(real.path().join("z.png"), "x").unwrap();
        std::os::unix::fs::symlink(real.path(), t.path().join("link")).unwrap();
        assert!(scan(t.path(), &[]).items.is_empty());
    }
}

//! The cache directory: which pictures have a thumbnail, which are still to
//! make (`Job`s, made off the async loop by `make`), and pruning the files
//! whose picture is gone or changed. Only files it names itself (16 hex
//! digits, `.jpg` or `.tmp`) are ever removed.

use std::collections::HashSet;
use std::path::{Path, PathBuf};

use spectra_core::model::WallpaperList;

use super::{key, render};

/// One thumbnail to make: the picture, the file, its key.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Job {
    pub src: PathBuf,
    pub dst: PathBuf,
    pub key: String,
}

pub struct ThumbCache {
    dir: PathBuf,
    /// Keys that failed to decode this run: not tried again until a restart
    /// (or the picture changes, which changes its key).
    failed: HashSet<String>,
}

impl ThumbCache {
    pub fn new(dir: PathBuf) -> Self {
        Self {
            dir,
            failed: HashSet::new(),
        }
    }

    /// Sets every item's `thumb` (the file, `""` while it is to be made,
    /// `None` when it failed or the picture can't be read) and returns the
    /// thumbnails still to make, in list order.
    pub fn fill(&self, list: &mut WallpaperList) -> Vec<Job> {
        let mut jobs = Vec::new();
        for item in &mut list.items {
            let src = PathBuf::from(&item.path);
            let Ok(meta) = std::fs::metadata(&src) else {
                item.thumb = None;
                continue;
            };
            let key = key(&src, &meta);
            let dst = self.dir.join(format!("{key}.jpg"));
            item.thumb = if dst.is_file() {
                Some(dst.to_string_lossy().into_owned())
            } else if self.failed.contains(&key) {
                None
            } else {
                jobs.push(Job { src, dst, key });
                Some(String::new())
            };
        }
        jobs
    }

    pub fn failed(&mut self, key: String) {
        self.failed.insert(key);
    }

    /// Removes the thumbnails no picture in `list` has (gone, or changed
    /// since). Nothing while the list is empty: a dir that is missing for a
    /// moment (unmounted) must not wipe the cache. Returns how many went.
    pub fn prune(&self, list: &WallpaperList) -> usize {
        if list.items.is_empty() {
            return 0;
        }
        let live: HashSet<String> = list
            .items
            .iter()
            .filter_map(|i| {
                let p = Path::new(&i.path);
                std::fs::metadata(p).ok().map(|m| key(p, &m))
            })
            .collect();
        let Ok(rd) = std::fs::read_dir(&self.dir) else {
            return 0;
        };
        let mut gone = 0;
        for e in rd.flatten() {
            let p = e.path();
            let ours = p.extension().is_some_and(|x| x == "jpg" || x == "tmp")
                && p.file_stem()
                    .and_then(|s| s.to_str())
                    .is_some_and(|s| s.len() == 16 && s.chars().all(|c| c.is_ascii_hexdigit()));
            let stem = p.file_stem().and_then(|s| s.to_str()).unwrap_or_default();
            if ours && !live.contains(stem) && std::fs::remove_file(&p).is_ok() {
                gone += 1;
            }
        }
        gone
    }

    /// Makes `jobs` on up to `workers` threads (blocking: run it on the
    /// blocking pool). Returns each job's key and whether it worked.
    pub fn make(dir: &Path, jobs: Vec<Job>, workers: usize) -> Vec<(String, bool)> {
        if let Err(e) = std::fs::create_dir_all(dir) {
            eprintln!("wallpaper: thumbnails: {}: {e}", dir.display());
            return jobs.into_iter().map(|j| (j.key, false)).collect();
        }
        let chunk = jobs.len().div_ceil(workers.max(1)).max(1);
        std::thread::scope(|s| {
            let handles: Vec<_> = jobs
                .chunks(chunk)
                .map(|part| {
                    s.spawn(move || {
                        part.iter()
                            .map(|j| {
                                // A decoder panic counts as a failure, never a retry.
                                let r = std::panic::catch_unwind(|| render(&j.src, &j.dst));
                                let ok = match r {
                                    Ok(Ok(())) => true,
                                    Ok(Err(e)) => {
                                        eprintln!("wallpaper: thumbnail: {e:#}");
                                        false
                                    }
                                    Err(_) => false,
                                };
                                (j.key.clone(), ok)
                            })
                            .collect::<Vec<_>>()
                    })
                })
                .collect();
            handles
                .into_iter()
                .flat_map(|h| h.join().unwrap_or_default())
                .collect()
        })
    }

    pub fn dir(&self) -> &Path {
        &self.dir
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::scan::scan;
    use image::{ImageFormat, RgbImage};
    use std::fs::{File, FileTimes};
    use std::time::{Duration, SystemTime};

    fn picture(p: &Path) {
        RgbImage::from_pixel(64, 36, image::Rgb([10, 200, 10]))
            .save_with_format(p, ImageFormat::Png)
            .unwrap();
    }

    fn set_mtime(p: &Path, secs: u64) {
        File::options()
            .write(true)
            .open(p)
            .unwrap()
            .set_times(
                FileTimes::new().set_modified(SystemTime::UNIX_EPOCH + Duration::from_secs(secs)),
            )
            .unwrap();
    }

    struct Env {
        _d: tempfile::TempDir,
        walls: PathBuf,
        cache: ThumbCache,
    }

    fn env() -> Env {
        let d = tempfile::tempdir().unwrap();
        let walls = d.path().join("w");
        std::fs::create_dir_all(&walls).unwrap();
        let cache = ThumbCache::new(d.path().join("thumbs"));
        Env {
            _d: d,
            walls,
            cache,
        }
    }

    impl Env {
        fn list(&self) -> WallpaperList {
            scan(&self.walls, &[])
        }
        fn make_all(&mut self) -> WallpaperList {
            let mut l = self.list();
            let jobs = self.cache.fill(&mut l);
            for (k, ok) in ThumbCache::make(self.cache.dir(), jobs, 2) {
                if !ok {
                    self.cache.failed(k);
                }
            }
            let mut l = self.list();
            assert!(self.cache.fill(&mut l).is_empty());
            l
        }
    }

    #[test]
    fn pending_then_ready() {
        let mut e = env();
        picture(&e.walls.join("a.png"));
        picture(&e.walls.join("b.png"));
        let mut l = e.list();
        let jobs = e.cache.fill(&mut l);
        assert_eq!(jobs.len(), 2);
        assert!(l.items.iter().all(|i| i.thumb.as_deref() == Some("")));
        let l = e.make_all();
        for i in &l.items {
            let t = i.thumb.as_deref().unwrap();
            assert!(t.ends_with(".jpg") && Path::new(t).is_file(), "{t}");
            assert!(t.starts_with(e.cache.dir().to_str().unwrap()));
        }
    }

    #[test]
    fn a_changed_picture_gets_a_new_thumbnail() {
        let mut e = env();
        let a = e.walls.join("a.png");
        picture(&a);
        set_mtime(&a, 1000);
        let old = e.make_all().items[0].thumb.clone().unwrap();
        set_mtime(&a, 2000);
        let mut l = e.list();
        let jobs = e.cache.fill(&mut l);
        assert_eq!(jobs.len(), 1, "mtime changed: made again");
        assert_eq!(l.items[0].thumb.as_deref(), Some(""));
        let new = e.make_all().items[0].thumb.clone().unwrap();
        assert_ne!(old, new);
        assert_eq!(e.cache.prune(&e.list()), 1, "the old one pruned");
        assert!(!Path::new(&old).exists());
        assert!(Path::new(&new).exists());
    }

    #[test]
    fn prune_removes_only_gone_pictures_and_only_its_files() {
        let mut e = env();
        picture(&e.walls.join("a.png"));
        picture(&e.walls.join("b.png"));
        let l = e.make_all();
        let other = e.cache.dir().join("notes.txt");
        std::fs::write(&other, "keep").unwrap();
        let stray_tmp = e.cache.dir().join("0123456789abcdef.tmp");
        std::fs::write(&stray_tmp, "x").unwrap();
        std::fs::remove_file(e.walls.join("b.png")).unwrap();
        assert_eq!(
            e.cache.prune(&e.list()),
            2,
            "b's thumbnail and the stray tmp"
        );
        assert!(Path::new(l.items[0].thumb.as_deref().unwrap()).exists());
        assert!(!Path::new(l.items[1].thumb.as_deref().unwrap()).exists());
        assert!(other.exists());
        // An empty list (dir gone for a moment) prunes nothing.
        std::fs::remove_file(e.walls.join("a.png")).unwrap();
        assert_eq!(e.cache.prune(&e.list()), 0);
        assert!(Path::new(l.items[0].thumb.as_deref().unwrap()).exists());
    }

    #[test]
    fn a_broken_picture_is_not_tried_again() {
        let mut e = env();
        std::fs::write(e.walls.join("bad.jpg"), "not a jpeg").unwrap();
        picture(&e.walls.join("good.png"));
        let l = e.make_all();
        let bad = l.items.iter().find(|i| i.rel == "bad.jpg").unwrap();
        assert_eq!(bad.thumb, None, "failed: the shell decodes it itself");
        let good = l.items.iter().find(|i| i.rel == "good.png").unwrap();
        assert!(good.thumb.as_deref().is_some_and(|t| !t.is_empty()));
    }
}

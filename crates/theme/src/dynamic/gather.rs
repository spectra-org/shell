//! The cached parts of the pictures the colours come from, or which of them
//! still need a decode.

use std::collections::HashSet;

use super::cache::Cache;
use super::combine::Part;
use super::follow::{Follow, Shown};
use super::hist::Store;
use super::picture_key;

/// (picture, cache key, what to decode).
pub type Job = (String, String, String);

pub enum Gathered {
    Ready(Vec<Part>),
    Decode(Vec<Job>),
}

/// Histograms are needed only to merge several pictures (`All`, `Pick`).
pub fn needs_hist(how: crate::Wallpapers, pictures: usize) -> bool {
    pictures > 1 && matches!(how, crate::Wallpapers::All | crate::Wallpapers::Pick)
}

/// Parts from the caches; a picture gone from disk joins `failed` and is
/// left out, as are pictures that failed before.
pub fn gather(
    set: &[Shown],
    f: &Follow,
    cache: &Cache,
    hists: &Store,
    failed: &mut HashSet<String>,
) -> Gathered {
    let need_hist = needs_hist(f.how(), set.len());
    let mut parts = Vec::new();
    let mut decode: Vec<Job> = Vec::new();
    for s in set {
        if failed.contains(&s.path) {
            continue;
        }
        let Some(key) = picture_key(&s.path) else {
            eprintln!("theme: {}: gone; leaving it out", s.path);
            failed.insert(s.path.clone());
            continue;
        };
        let analysis = cache.get(&key);
        let hist = if need_hist { hists.get(&key) } else { None };
        match analysis {
            Some(analysis) if !need_hist || hist.is_some() => parts.push(Part {
                analysis,
                hist,
                weight: s.weight,
                main: s.main,
            }),
            _ => {
                if !decode.iter().any(|(p, _, _)| *p == s.path) {
                    decode.push((s.path.clone(), key, f.source_for(&s.path)));
                }
            }
        }
    }
    if decode.is_empty() {
        Gathered::Ready(parts)
    } else {
        Gathered::Decode(decode)
    }
}

/// The picture the shell waits for before it starts the colour change:
/// the first one new since `before`, else main's.
pub fn source_of(set: &[Shown], before: Option<&[Shown]>) -> String {
    let new = set
        .iter()
        .find(|s| before.is_none_or(|b| !b.iter().any(|o| o.path == s.path)));
    new.or_else(|| set.iter().find(|s| s.main))
        .or(set.first())
        .map(|s| s.path.clone())
        .unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn shown(p: &str, main: bool) -> Shown {
        Shown {
            path: p.into(),
            weight: 1.0,
            main,
        }
    }

    #[test]
    fn the_source_is_the_new_picture() {
        let a = [shown("/a", true), shown("/b", false)];
        assert_eq!(source_of(&a, None), "/a");
        let b = [shown("/a", true), shown("/c", false)];
        assert_eq!(source_of(&b, Some(&a)), "/c");
        assert_eq!(source_of(&b, Some(&b)), "/a");
    }

    #[test]
    fn one_picture_needs_no_histogram() {
        use crate::Wallpapers::*;
        assert!(!needs_hist(All, 1));
        assert!(needs_hist(All, 2));
        assert!(needs_hist(Pick, 3));
        assert!(!needs_hist(Main, 3));
        assert!(!needs_hist(Nudge, 3));
    }

    #[test]
    fn missing_parts_are_decoded_and_gone_ones_left_out() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("a.png");
        std::fs::write(&p, "x").unwrap();
        let p = p.to_string_lossy().into_owned();
        let mut f = Follow::new("main", vec![]);
        f.how = crate::Wallpapers::All;
        let set = [shown(&p, true), shown("/nope.png", false)];
        let mut failed = HashSet::new();
        let cache = Cache::open(None);
        let hists = Store::new(None);
        match gather(&set, &f, &cache, &hists, &mut failed) {
            Gathered::Decode(j) => assert_eq!(j.len(), 1),
            Gathered::Ready(_) => panic!("nothing cached"),
        }
        assert!(failed.contains("/nope.png"));
    }
}

//! Per-monitor wallpaper resolution and rotation.

use std::path::{Path, PathBuf};

use spectra_core::model::{
    Mode, Monitor, Roles, WallpaperItem, WallpaperList, WallpaperMap, WallpaperView,
};

use crate::{Config, Picks};

fn role_or_match(spec: &str, m: &Monitor, roles: &Roles) -> bool {
    match roles.slot(spec) {
        Some(slot) => slot == Some(m.name.as_str()),
        None => m.matches(spec),
    }
}

/// Names of the monitors a `match` spec selects.
pub fn targets(spec: &str, monitors: &[Monitor], roles: &Roles) -> Vec<String> {
    monitors
        .iter()
        .filter(|m| role_or_match(spec, m, roles))
        .map(|m| m.name.clone())
        .collect()
}

/// `safe`: a share is on or lingering, or `privacy.share_wallpaper` is held.
/// `image`: `wallpaper.image` as the modes resolve it. With `safe` every
/// monitor shows `modes.sharing`, so switching the shared screen never leaks.
pub fn resolve(
    cfg: &Config,
    picks: &Picks,
    monitors: &[Monitor],
    roles: &Roles,
    image: Option<&str>,
    safe: bool,
    exists: &dyn Fn(&Path) -> bool,
) -> WallpaperMap {
    let sharing = cfg.mode_paths(picks).get(&Mode::Sharing).cloned();
    let image = image.map(|p| cfg.abs(p));
    let ok = |p: PathBuf| exists(&p).then(|| p.to_string_lossy().into_owned());
    monitors
        .iter()
        .map(|m| {
            let name = &m.name;
            let path = sharing
                .clone()
                .filter(|_| safe)
                .and_then(ok)
                .or_else(|| image.clone().and_then(ok))
                .or_else(|| picks.monitors.get(name).and_then(|p| ok(PathBuf::from(p))))
                .or_else(|| picks.default.as_ref().and_then(|p| ok(PathBuf::from(p))))
                .or_else(|| cfg.default.as_ref().and_then(|p| ok(cfg.abs(p))));
            let fit = cfg
                .monitors
                .iter()
                .find(|o| role_or_match(&o.matcher, m, roles))
                .and_then(|o| o.fit)
                .unwrap_or(cfg.fit);
            (name.clone(), WallpaperView { path, fit })
        })
        .collect()
}

/// A random non-private image under `folder` that is not showing now
/// (`shown`).
pub fn rotation_pick(
    list: &WallpaperList,
    folder: &str,
    shown: &[String],
    rng: &mut fastrand::Rng,
) -> Option<String> {
    let cands: Vec<&WallpaperItem> = list
        .items
        .iter()
        .filter(|i| !i.private)
        .filter(|i| folder.is_empty() || Path::new(&i.rel).starts_with(folder))
        .filter(|i| !shown.contains(&i.path))
        .collect();
    if cands.is_empty() {
        return None;
    }
    Some(cands[rng.usize(..cands.len())].path.clone())
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{Fit, WallpaperItem};

    fn mon(name: &str, desc: &str) -> Monitor {
        Monitor {
            name: name.into(),
            x: 0,
            width: 1,
            height: 1,
            active_ws: 1,
            special_ws: None,
            description: desc.into(),
            ..Default::default()
        }
    }
    fn ms() -> Vec<Monitor> {
        vec![mon("DP-1", "AOC U34"), mon("DP-3", "Dell")]
    }
    fn roles() -> Roles {
        Roles {
            main: Some("DP-1".into()),
            comms: Some("DP-3".into()),
            media: None,
            ..Default::default()
        }
    }
    fn cfg(t: &str) -> Config {
        toml::from_str(t).unwrap()
    }
    fn run(c: &Config, p: &Picks, image: Option<&str>, safe: bool) -> WallpaperMap {
        resolve(c, p, &ms(), &roles(), image, safe, &|_| true)
    }
    fn path<'a>(m: &'a WallpaperMap, n: &str) -> Option<&'a str> {
        m[n].path.as_deref()
    }
    const BASE: &str = "dir = \"/w\"\n[modes]\nsharing = \"safe.jpg\"\ngaming = \"g.jpg\"\n";

    #[test]
    fn resolve_order() {
        let c = cfg(&format!("default = \"d.jpg\"\n{BASE}"));
        let mut p = Picks::default();
        p.monitors.insert("DP-1".into(), "/p/m.jpg".into());
        p.default = Some("/p/def.jpg".into());
        let m = run(&c, &p, None, false);
        assert_eq!(path(&m, "DP-1"), Some("/p/m.jpg"));
        assert_eq!(path(&m, "DP-3"), Some("/p/def.jpg"));
        let m = run(&c, &Picks::default(), None, false);
        assert_eq!(path(&m, "DP-3"), Some("/w/d.jpg"));
        let m = run(&cfg("dir = \"/w\""), &Picks::default(), None, false);
        assert_eq!(path(&m, "DP-1"), None);
        assert_eq!(m["DP-1"].fit, Fit::Cover);
    }

    #[test]
    fn safe_covers_every_monitor() {
        let m = run(&cfg(BASE), &Picks::default(), None, true);
        assert_eq!(path(&m, "DP-1"), Some("/w/safe.jpg"));
        assert_eq!(path(&m, "DP-3"), Some("/w/safe.jpg"));
        // The mode alone does nothing: the caller folds it into `safe`.
        let m = run(&cfg(BASE), &Picks::default(), None, false);
        assert_eq!(path(&m, "DP-1"), None);
    }

    #[test]
    fn picked_mode_wallpaper_beats_config() {
        let mut p = Picks::default();
        p.modes.insert(Mode::Sharing, "/p/picked.jpg".into());
        let on = |t: &str| Config {
            picker_choices: true,
            ..cfg(t)
        };
        let m = run(&on(BASE), &p, None, true);
        assert_eq!(path(&m, "DP-3"), Some("/p/picked.jpg"));
        // Off (the default): set aside, the config's wins.
        let m = run(&cfg(BASE), &p, None, true);
        assert_eq!(path(&m, "DP-3"), Some("/w/safe.jpg"));
        // Without a config entry too.
        let m = run(&on("dir = \"/w\""), &p, None, true);
        assert_eq!(path(&m, "DP-1"), Some("/p/picked.jpg"));
        let m = run(&cfg(BASE), &p, Some("g.jpg"), false);
        assert_eq!(path(&m, "DP-1"), Some("/w/g.jpg"));
    }

    #[test]
    fn gaming_mode_applies_everywhere_below_sharing() {
        let m = run(&cfg(BASE), &Picks::default(), Some("g.jpg"), true);
        assert_eq!(path(&m, "DP-1"), Some("/w/safe.jpg"));
        let m = run(&cfg(BASE), &Picks::default(), Some("g.jpg"), false);
        assert_eq!(path(&m, "DP-1"), Some("/w/g.jpg"));
        assert_eq!(path(&m, "DP-3"), Some("/w/g.jpg"));
    }

    #[test]
    fn missing_file_falls_through() {
        let c = cfg(&format!("default = \"d.jpg\"\n{BASE}"));
        let p = Picks {
            default: Some("/p/gone.jpg".into()),
            ..Default::default()
        };
        let m = resolve(&c, &p, &ms(), &roles(), None, false, &|x| {
            x != Path::new("/p/gone.jpg")
        });
        assert_eq!(path(&m, "DP-1"), Some("/w/d.jpg"));
    }

    #[test]
    fn fit_override_by_role() {
        let c = cfg("[[monitors]]\nmatch = \"comms\"\nfit = \"contain\"");
        let m = run(&c, &Picks::default(), None, false);
        assert_eq!(m["DP-3"].fit, Fit::Contain);
        assert_eq!(m["DP-1"].fit, Fit::Cover);
    }

    #[test]
    fn targets_spec() {
        assert_eq!(targets("comms", &ms(), &roles()), vec!["DP-3"]);
        assert_eq!(targets("DP-1", &ms(), &roles()), vec!["DP-1"]);
        assert_eq!(targets("desc:AOC", &ms(), &roles()), vec!["DP-1"]);
        assert!(targets("nope", &ms(), &roles()).is_empty());
        assert!(targets("media", &ms(), &roles()).is_empty());
    }

    fn item(rel: &str, private: bool) -> WallpaperItem {
        WallpaperItem {
            path: format!("/w/{rel}"),
            rel: rel.into(),
            private,
            thumb: None,
        }
    }

    #[test]
    fn rotation_pick_excludes_current_and_private() {
        let l = WallpaperList {
            dir: "/w".into(),
            items: vec![item("a", false), item("b", false), item("c", true)],
            ..Default::default()
        };
        let mut rng = fastrand::Rng::with_seed(7);
        for _ in 0..50 {
            assert_eq!(
                rotation_pick(&l, "", &["/w/a".into()], &mut rng).as_deref(),
                Some("/w/b")
            );
        }
        let one = WallpaperList {
            dir: "/w".into(),
            items: vec![item("a", false)],
            ..Default::default()
        };
        assert_eq!(rotation_pick(&one, "", &["/w/a".into()], &mut rng), None);
        let l = WallpaperList {
            dir: "/w".into(),
            items: vec![
                item("x", false),
                item("sub/y", false),
                item("subx/z", false),
            ],
            ..Default::default()
        };
        for _ in 0..20 {
            assert_eq!(
                rotation_pick(&l, "sub", &[], &mut rng).as_deref(),
                Some("/w/sub/y")
            );
        }
    }
}

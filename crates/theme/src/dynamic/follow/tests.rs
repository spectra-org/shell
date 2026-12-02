use super::*;
use spectra_core::model::{Fit, WallpaperItem, WallpaperView};

fn mon(name: &str, width: i32) -> Monitor {
    Monitor {
        name: name.into(),
        x: 0,
        width,
        height: 1440,
        active_ws: 1,
        special_ws: None,
        description: String::new(),
        ..Default::default()
    }
}

fn view(p: &str) -> WallpaperView {
    WallpaperView {
        path: Some(p.into()),
        fit: Fit::default(),
    }
}

fn follow(how: Wallpapers) -> Follow {
    let mut f = Follow::new("main", vec!["/w/safe.jpg".into()]);
    f.how = how;
    f.monitors = vec![mon("DP-1", 2560), mon("DP-2", 2560), mon("DP-3", 1280)];
    f.map = [
        ("DP-1", "/w/a.jpg"),
        ("DP-2", "/w/b.jpg"),
        ("DP-3", "/w/c.jpg"),
    ]
    .into_iter()
    .map(|(m, p)| (m.to_string(), view(p)))
    .collect();
    f
}

fn paths(f: &Follow) -> Option<Vec<String>> {
    f.desired()
        .map(|s| s.into_iter().map(|s| s.path).collect::<Vec<_>>())
}

fn one(f: &Follow) -> Option<String> {
    paths(f).map(|mut p| {
        assert_eq!(p.len(), 1, "{p:?}");
        p.remove(0)
    })
}

#[test]
fn main_follows_the_role_then_any() {
    let mut f = follow(Wallpapers::Main);
    f.roles.main = Some("DP-2".into());
    assert_eq!(one(&f).as_deref(), Some("/w/b.jpg"));
    f.spec = "DP-3".into();
    assert_eq!(one(&f).as_deref(), Some("/w/c.jpg"));
    f.spec = "main".into();
    f.roles.main = None;
    assert_eq!(one(&f).as_deref(), Some("/w/a.jpg"));
}

#[test]
fn all_takes_every_connected_monitor_and_marks_main() {
    let mut f = follow(Wallpapers::All);
    f.roles.main = Some("DP-2".into());
    let s = f.desired().unwrap();
    assert_eq!(
        s.iter().map(|s| s.path.as_str()).collect::<Vec<_>>(),
        ["/w/a.jpg", "/w/b.jpg", "/w/c.jpg"]
    );
    assert_eq!(
        s.iter().map(|s| s.main).collect::<Vec<_>>(),
        [false, true, false]
    );
    assert!(s.iter().all(|s| s.weight == 1.0));
    // A disconnected monitor's picture doesn't count.
    f.monitors.pop();
    assert_eq!(paths(&f).unwrap().len(), 2);
    // Nor one showing no picture.
    f.map.get_mut("DP-1").unwrap().path = None;
    assert_eq!(paths(&f).unwrap(), ["/w/b.jpg"]);
}

#[test]
fn area_weighs_by_pixels() {
    let mut f = follow(Wallpapers::All);
    f.weight = Weight::Area;
    let w: Vec<f64> = f.desired().unwrap().iter().map(|s| s.weight).collect();
    assert_eq!(w, [2560.0 * 1440.0, 2560.0 * 1440.0, 1280.0 * 1440.0]);
}

#[test]
fn before_the_monitors_are_known_the_map_counts() {
    let mut f = follow(Wallpapers::All);
    f.monitors.clear();
    assert_eq!(paths(&f).unwrap().len(), 3);
}

#[test]
fn held_while_sharing_and_when_any_shows_the_safe_picture() {
    for how in [Wallpapers::All, Wallpapers::Main] {
        let mut f = follow(how);
        f.roles.main = Some("DP-1".into());
        f.hold = true;
        assert_eq!(f.desired(), None);
        f.hold = false;
        f.map.insert("DP-1".into(), view("/w/safe.jpg"));
        assert_eq!(f.desired(), None);
    }
    // With all monitors, the safe picture on a side monitor holds too.
    let mut f = follow(Wallpapers::All);
    f.map.insert("DP-3".into(), view("/w/safe.jpg"));
    assert_eq!(f.desired(), None);
}

#[test]
fn main_previews_only_on_its_monitor() {
    let mut f = follow(Wallpapers::Main);
    f.roles.main = Some("DP-2".into());
    f.set_preview(Some("/w/p.jpg".into()), Some("DP-2"));
    assert_eq!(one(&f).as_deref(), Some("/w/p.jpg"));
    f.set_preview(None, Some("DP-2"));
    assert_eq!(one(&f).as_deref(), Some("/w/b.jpg"));
    f.set_preview(Some("/w/q.jpg".into()), None);
    assert_eq!(one(&f).as_deref(), Some("/w/q.jpg"));
    f.set_preview(Some("/w/p.jpg".into()), Some("DP-1"));
    assert_eq!(one(&f).as_deref(), Some("/w/b.jpg"));
    assert!(f.preview.is_none());
    f.set_preview(Some("/w/q.jpg".into()), None);
    f.hold = true;
    assert_eq!(f.desired(), None);
}

#[test]
fn all_previews_on_any_monitor() {
    let mut f = follow(Wallpapers::All);
    f.set_preview(Some("/w/p.jpg".into()), Some("DP-3"));
    assert_eq!(paths(&f).unwrap(), ["/w/a.jpg", "/w/b.jpg", "/w/p.jpg"]);
    f.set_preview(Some("/w/p.jpg".into()), None);
    assert_eq!(paths(&f).unwrap(), ["/w/p.jpg", "/w/p.jpg", "/w/p.jpg"]);
    // An unknown monitor's preview changes nothing.
    f.set_preview(Some("/w/p.jpg".into()), Some("DP-9"));
    assert_eq!(paths(&f).unwrap(), ["/w/a.jpg", "/w/b.jpg", "/w/c.jpg"]);
    assert!(f.preview.is_none());
    f.set_preview(Some("/w/p.jpg".into()), Some("DP-3"));
    f.set_preview(None, Some("DP-3"));
    assert!(f.preview.is_none());
}

#[test]
fn nothing_shown_nothing_followed() {
    let mut f = Follow::new("main", vec![]);
    assert_eq!(f.desired(), None);
    f.map.insert(
        "DP-1".into(),
        WallpaperView {
            path: None,
            fit: Fit::default(),
        },
    );
    assert_eq!(f.desired(), None);
}

#[test]
fn decodes_the_thumbnail_when_made() {
    let mut f = follow(Wallpapers::All);
    let item = |p: &str, t: Option<&str>| WallpaperItem {
        path: p.into(),
        rel: p.into(),
        private: false,
        thumb: t.map(String::from),
    };
    f.set_list(&WallpaperList {
        items: vec![
            item("/w/a.jpg", Some("/c/a.jpg")),
            item("/w/b.jpg", Some("")),
            item("/w/c.jpg", None),
        ],
        ..WallpaperList::default()
    });
    assert_eq!(f.source_for("/w/a.jpg"), "/c/a.jpg");
    assert_eq!(f.source_for("/w/b.jpg"), "/w/b.jpg");
    assert_eq!(f.source_for("/w/c.jpg"), "/w/c.jpg");
}

fn with_sets(f: &mut Follow, active: Option<(&str, &[&str])>) {
    use spectra_core::model::{ActiveSet, WallpaperSet};
    let set = |name: &str, seed: Option<&str>| WallpaperSet {
        name: name.into(),
        seed: seed.map(String::from),
        ..WallpaperSet::default()
    };
    f.set_list(&WallpaperList {
        sets: vec![
            set("Right", Some("DP-3")),
            set("All", Some("all")),
            set("Plain", None),
        ],
        set: active.map(|(name, changed)| ActiveSet {
            name: name.into(),
            changed: changed.iter().map(|c| c.to_string()).collect(),
        }),
        ..WallpaperList::default()
    });
}

#[test]
fn an_unchanged_sets_seed_picks_the_picture() {
    let mut f = follow(Wallpapers::Main);
    with_sets(&mut f, Some(("Right", &[])));
    assert_eq!(one(&f).as_deref(), Some("/w/c.jpg"));
    // Changed by hand: [theme] again.
    with_sets(&mut f, Some(("Right", &["DP-1"])));
    assert_eq!(one(&f).as_deref(), Some("/w/a.jpg"));
    // No seed: [theme].
    with_sets(&mut f, Some(("Plain", &[])));
    assert_eq!(one(&f).as_deref(), Some("/w/a.jpg"));
    assert!(f.any_all());
}

#[test]
fn a_seed_of_all_merges_every_picture() {
    let mut f = follow(Wallpapers::Main);
    with_sets(&mut f, Some(("All", &[])));
    assert_eq!(f.how(), Wallpapers::All);
    assert_eq!(paths(&f).unwrap().len(), 3);
}

#[test]
fn a_set_preview_uses_its_pictures_and_seed() {
    let mut f = follow(Wallpapers::Main);
    with_sets(&mut f, None);
    f.set_preview_set(
        Some("Right"),
        [("DP-3".to_string(), "/w/x.jpg".to_string())].into(),
    );
    assert!(f.previewing());
    assert_eq!(one(&f).as_deref(), Some("/w/x.jpg"));
    f.set_preview_set(None, Default::default());
    assert!(!f.previewing());
    assert_eq!(one(&f).as_deref(), Some("/w/a.jpg"));
}

use super::*;
use crate::displays::fake::output;

#[test]
fn scales_snap_to_what_hyprland_takes() {
    let m = VideoMode {
        width: 1280,
        height: 720,
        refresh: 60.0,
    };
    // Hyprland itself turned 1.5 into 1.6 on 1280x720 (nested, 0.57.2).
    assert_eq!(snap_scale(&m, 1.5), 1.6);
    assert!((snap_scale(&m, 1.33) - 4.0 / 3.0).abs() < 1e-9);
    assert_eq!(snap_scale(&m, 1.0), 1.0);
    let qhd = VideoMode {
        width: 2560,
        height: 1440,
        refresh: 60.0,
    };
    assert_eq!(snap_scale(&qhd, 1.25), 1.25);
    assert_eq!(snap_scale(&qhd, 9.0), 4.0);
    let panel = VideoMode {
        width: 1920,
        height: 1200,
        refresh: 60.0,
    };
    assert_eq!(snap_scale(&panel, 1.25), 1.25);
}

fn desk() -> Vec<Output> {
    vec![
        output("DP-2", "B", 2560, 1440, -2560, 0),
        output("DP-1", "A", 3440, 1440, 0, 0),
        output("DP-3", "C", 2560, 1440, 3440, 0),
    ]
}

fn now(outputs: &[Output]) -> Vec<OutputSetting> {
    outputs.iter().map(|o| o.now.clone()).collect()
}

#[test]
fn a_desk_is_valid_and_overlaps_are_not() {
    let d = desk();
    let mut s = now(&d);
    assert_eq!(validate(&s, &d), Ok(()));
    s[2].x = 3000;
    assert_eq!(
        validate(&s, &d),
        Err(Problem::Overlap("DP-1".into(), "DP-3".into()))
    );
    // Mirroring takes no room.
    s[2].mirror = Some("DP-1".into());
    assert_eq!(validate(&s, &d), Ok(()));
    s[1].enabled = false;
    assert_eq!(
        validate(&s, &d),
        Err(Problem::MirrorOfHidden("DP-3".into(), "DP-1".into()))
    );
    for x in &mut s {
        x.enabled = false;
    }
    assert_eq!(validate(&s, &d), Err(Problem::NothingOn));
    let mut t = now(&d);
    t[0].output = "HDMI-A-9".into();
    assert_eq!(validate(&t, &d), Err(Problem::Unknown("HDMI-A-9".into())));
}

#[test]
fn a_dropped_output_snaps_to_an_edge_and_out_of_overlaps() {
    let d = desk();
    let mut s = now(&d);
    // Dropped a little off DP-1's right edge and low: snaps to x 3440, y 0.
    s[2].x = 3470;
    s[2].y = 30;
    snap(&mut s, "DP-3");
    assert_eq!((s[2].x, s[2].y), (3440, 0));
    // Dropped into DP-1: pushed out the short way.
    s[2].x = 3000;
    s[2].y = 0;
    snap(&mut s, "DP-3");
    assert_eq!((s[2].x, s[2].y), (3440, 0));
    // Far below everything: slides up to touch.
    s[2].x = 0;
    s[2].y = 5000;
    snap(&mut s, "DP-3");
    assert_eq!((s[2].x, s[2].y), (0, 1440));
    assert_eq!(validate(&s, &d), Ok(()));
}

#[test]
fn snapping_counts_scale_and_rotation() {
    let d = desk();
    let mut s = now(&d);
    s[2].scale = 2.0;
    s[2].transform = 1;
    s[2].x = 3470;
    s[2].y = 10;
    snap(&mut s, "DP-3");
    assert_eq!((s[2].x, s[2].y), (3440, 0));
    assert_eq!(s[2].logical(), (720, 1280));
}

#[test]
fn presets() {
    let mut d = desk();
    d[0].now.enabled = false;
    let e = extend(&d);
    let xs: Vec<(&str, i32, bool)> = e
        .iter()
        .map(|s| (s.output.as_str(), s.x, s.enabled))
        .collect();
    // Today's order, the one that was off last.
    assert_eq!(
        xs,
        [
            ("DP-1", 0, true),
            ("DP-3", 3440, true),
            ("DP-2", 6000, true)
        ]
    );
    assert_eq!(validate(&e, &d), Ok(()));

    let m = mirror(&d, "DP-1");
    assert!(m.iter().all(|s| s.enabled));
    assert_eq!(m[0].mirror.as_deref(), Some("DP-1"));
    assert_eq!(m[1].mirror, None);
    assert_eq!(validate(&m, &d), Ok(()));

    let o = only(&d, "DP-3");
    let on: Vec<&str> = o
        .iter()
        .filter(|s| s.enabled)
        .map(|s| s.output.as_str())
        .collect();
    assert_eq!(on, ["DP-3"]);
    assert_eq!((o[2].x, o[2].y), (0, 0));
    assert_eq!(validate(&o, &d), Ok(()));
}

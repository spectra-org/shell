use super::*;
use spectra_core::model::Window;

/// Monitors (connector, serial) and where workspaces' windows are.
fn snap(mons: &[(&str, &str)], ws: &[(i64, &str)]) -> Snapshot {
    Snapshot {
        monitors: mons
            .iter()
            .map(|(n, s)| Monitor {
                name: (*n).into(),
                serial: (*s).into(),
                ..Monitor::default()
            })
            .collect(),
        windows: ws
            .iter()
            .map(|(w, m)| Window {
                class: "foot".into(),
                pid: 1,
                content_type: String::new(),
                workspace: *w,
                monitor: (*m).into(),
                hidden: false,
                ..Default::default()
            })
            .collect(),
    }
}

fn mv(ws: i64, to: &str) -> WorkspaceMove {
    WorkspaceMove {
        workspace: ws,
        monitor: to.into(),
    }
}

#[test]
fn a_port_change_brings_the_workspaces_back() {
    let mut r = WorkspaceRescue::default();
    let desk = [("DP-1", "A"), ("DP-2", "B")];
    let s = r.observe(
        &snap(&desk, &[(1, "DP-1"), (5, "DP-2")]),
        Some("DP-1"),
        false,
    );
    assert!(s.moves.is_empty() && s.dirty);
    assert_eq!(r.homes[&5], "serial:B");

    // B unplugged: Hyprland put 5 on DP-1 (the main one): nothing to do,
    // its home stays B.
    let s = r.observe(
        &snap(&[("DP-1", "A")], &[(1, "DP-1"), (5, "DP-1")]),
        Some("DP-1"),
        false,
    );
    assert_eq!(s, Step::default());
    let s = r.observe(
        &snap(&[("DP-1", "A")], &[(1, "DP-1"), (5, "DP-1")]),
        Some("DP-1"),
        false,
    );
    assert!(!s.dirty);
    assert_eq!(r.homes[&5], "serial:B");

    // B back on another port: Hyprland leaves 5 where it is; this moves it.
    let back = [("DP-1", "A"), ("DP-7", "B")];
    let s = r.observe(
        &snap(&back, &[(1, "DP-1"), (5, "DP-1")]),
        Some("DP-1"),
        false,
    );
    assert_eq!(s.moves, [mv(5, "DP-7")]);
    // Before and after the move lands: home unchanged.
    let s = r.observe(
        &snap(&back, &[(1, "DP-1"), (5, "DP-1")]),
        Some("DP-1"),
        false,
    );
    assert_eq!(s, Step::default());
    let s = r.observe(
        &snap(&back, &[(1, "DP-1"), (5, "DP-7")]),
        Some("DP-1"),
        false,
    );
    assert_eq!(s, Step::default());
    assert_eq!(r.homes[&5], "serial:B");
}

#[test]
fn a_gone_monitors_workspaces_go_to_the_main_one() {
    let mut r = WorkspaceRescue::default();
    let three = [("DP-2", "B"), ("DP-1", "A"), ("DP-3", "C")];
    r.observe(
        &snap(&three, &[(1, "DP-1"), (2, "DP-2"), (3, "DP-3")]),
        Some("DP-1"),
        false,
    );
    // C gone; Hyprland put 3 on DP-2: it goes to the main monitor.
    let two = [("DP-2", "B"), ("DP-1", "A")];
    let s = r.observe(
        &snap(&two, &[(1, "DP-1"), (2, "DP-2"), (3, "DP-2")]),
        Some("DP-1"),
        false,
    );
    assert_eq!(s.moves, [mv(3, "DP-1")]);
    // You move it on yourself once it landed: that is its home now.
    r.observe(
        &snap(&two, &[(1, "DP-1"), (2, "DP-2"), (3, "DP-1")]),
        Some("DP-1"),
        false,
    );
    let s = r.observe(
        &snap(&two, &[(1, "DP-1"), (2, "DP-2"), (3, "DP-2")]),
        Some("DP-1"),
        false,
    );
    assert!(s.dirty);
    assert_eq!(r.homes[&3], "serial:B");
}

#[test]
fn across_the_fallback_output() {
    let mut r = WorkspaceRescue::default();
    r.observe(
        &snap(&[("DP-1", "A")], &[(1, "DP-1"), (5, "DP-1")]),
        Some("DP-1"),
        false,
    );
    // Everything gone: Hyprland's FALLBACK holds them; nothing to plan.
    let s = r.observe(
        &snap(&[("FALLBACK", "")], &[(1, "FALLBACK"), (5, "FALLBACK")]),
        None,
        false,
    );
    assert_eq!(s, Step::default());
    // A projector comes first: Hyprland moves all to it; their home stays A.
    let s = r.observe(
        &snap(&[("HDMI-A-1", "Z")], &[(1, "HDMI-A-1"), (5, "HDMI-A-1")]),
        Some("HDMI-A-1"),
        false,
    );
    assert_eq!(s, Step::default());
    // A back beside it: both go home.
    let s = r.observe(
        &snap(
            &[("HDMI-A-1", "Z"), ("DP-1", "A")],
            &[(1, "HDMI-A-1"), (5, "HDMI-A-1")],
        ),
        Some("DP-1"),
        false,
    );
    assert_eq!(s.moves, [mv(1, "DP-1"), mv(5, "DP-1")]);
}

#[test]
fn stand_ins_are_emptied_and_the_first_look_moves_nothing_else() {
    let mut r = WorkspaceRescue::new([(5, "serial:B".to_string())].into());
    // At start 5 sits on A though its home B is connected: left alone.
    let s = r.observe(
        &snap(&[("DP-1", "A"), ("DP-2", "B")], &[(5, "DP-1")]),
        Some("DP-1"),
        false,
    );
    assert!(s.moves.is_empty());
    assert_eq!(r.homes[&5], "serial:A");
    // A workspace left on a headless output is moved off it.
    let mut r = WorkspaceRescue::default();
    let s = r.observe(
        &snap(&[("DP-1", "A"), ("HEADLESS-2", "")], &[(7, "HEADLESS-2")]),
        Some("DP-1"),
        false,
    );
    assert_eq!(s.moves, [mv(7, "DP-1")]);
}

#[test]
fn holds_while_the_dock_layouts_restore() {
    let mut r = WorkspaceRescue::default();
    r.observe(
        &snap(&[("DP-1", "A"), ("DP-2", "B")], &[(5, "DP-2")]),
        None,
        false,
    );
    let s = r.observe(
        &snap(&[("DP-1", "A"), ("DP-7", "B")], &[(5, "DP-1")]),
        None,
        true,
    );
    assert!(s.moves.is_empty());
}

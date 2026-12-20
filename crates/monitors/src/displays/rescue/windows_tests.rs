use super::*;
use spectra_core::model::{Snapshot, Window};

/// Monitors (connector, serial), each with a range of 10 by its place.
fn scheme(mons: &[(&str, &str, i64)]) -> WorkspaceScheme {
    WorkspaceScheme::PerOutput(
        mons.iter()
            .map(|(n, _, base)| (n.to_string(), (base * 10 + 1, base * 10 + 10)))
            .collect(),
    )
}

/// Windows (address, workspace, connector).
fn snap(mons: &[(&str, &str, i64)], wins: &[(&str, i64, &str)]) -> Snapshot {
    Snapshot {
        monitors: mons
            .iter()
            .map(|(n, s, _)| Monitor {
                name: (*n).into(),
                serial: (*s).into(),
                ..Monitor::default()
            })
            .collect(),
        windows: wins
            .iter()
            .map(|(a, ws, m)| Window {
                address: (*a).into(),
                class: "foot".into(),
                workspace: *ws,
                monitor: (*m).into(),
                ..Window::default()
            })
            .collect(),
    }
}

fn observe(r: &mut WindowRescue, mons: &[(&str, &str, i64)], wins: &[(&str, i64, &str)]) -> Step {
    let s = snap(mons, wins);
    let sc = scheme(mons);
    r.observe(&Now {
        snap: &s,
        main: Some("eDP-1"),
        scheme: &sc,
        hold: false,
    })
}

fn wm(a: &str, ws: i64, m: &str) -> WindowMove {
    WindowMove {
        address: a.into(),
        workspace: ws,
        monitor: m.into(),
    }
}

const DOCKED: [(&str, &str, i64); 2] = [("eDP-1", "L", 0), ("DP-1", "X", 1)];
const ALONE: [(&str, &str, i64); 1] = [("eDP-1", "L", 0)];

#[test]
fn a_gone_monitors_windows_go_to_the_same_slots_and_come_back() {
    let mut r = WindowRescue::default();
    let s = observe(
        &mut r,
        &DOCKED,
        &[
            ("0xa", 12, "DP-1"),
            ("0xb", 13, "DP-1"),
            ("0xc", 4, "eDP-1"),
        ],
    );
    assert_eq!(s, Step::default());

    // Undocked: Hyprland put 12 and 13 on the panel, out of its range.
    let s = observe(
        &mut r,
        &ALONE,
        &[
            ("0xa", 12, "eDP-1"),
            ("0xb", 13, "eDP-1"),
            ("0xc", 4, "eDP-1"),
        ],
    );
    assert_eq!(
        s.windows,
        vec![wm("0xa", 2, "eDP-1"), wm("0xb", 3, "eDP-1")]
    );
    assert!(s.dirty);
    assert_eq!(r.away["0xa"].home, "serial:X");
    assert_eq!(r.away["0xa"].slot, 2);

    // Seen there; nothing else moves while the set holds.
    let here = [
        ("0xa", 2, "eDP-1"),
        ("0xb", 3, "eDP-1"),
        ("0xc", 4, "eDP-1"),
    ];
    let s = observe(&mut r, &ALONE, &here);
    assert!(s.windows.is_empty() && s.dirty);
    assert!(!observe(&mut r, &ALONE, &here).dirty);

    // Docked again: back to their slots on DP-1.
    let s = observe(&mut r, &DOCKED, &here);
    assert_eq!(
        s.windows,
        vec![wm("0xa", 12, "DP-1"), wm("0xb", 13, "DP-1")]
    );
    assert!(r.away.is_empty());
}

#[test]
fn home_by_identity_on_another_port_and_range() {
    let mut r = WindowRescue::default();
    observe(&mut r, &DOCKED, &[("0xa", 15, "DP-1")]);
    observe(&mut r, &ALONE, &[("0xa", 15, "eDP-1")]);
    // The same monitor (serial X) back on DP-2, now the third range.
    let back = [("eDP-1", "L", 0), ("DP-3", "Y", 1), ("DP-2", "X", 2)];
    let s = observe(&mut r, &back, &[("0xa", 5, "eDP-1")]);
    assert_eq!(s.windows, vec![wm("0xa", 25, "DP-2")]);
}

#[test]
fn a_window_you_moved_stays() {
    let mut r = WindowRescue::default();
    observe(&mut r, &DOCKED, &[("0xa", 12, "DP-1"), ("0xb", 13, "DP-1")]);
    observe(
        &mut r,
        &ALONE,
        &[("0xa", 12, "eDP-1"), ("0xb", 13, "eDP-1")],
    );
    observe(&mut r, &ALONE, &[("0xa", 2, "eDP-1"), ("0xb", 3, "eDP-1")]);
    // You put 0xa on 7; 0xb was closed.
    let s = observe(&mut r, &ALONE, &[("0xa", 7, "eDP-1")]);
    assert!(s.dirty && r.away.is_empty());
    let s = observe(&mut r, &DOCKED, &[("0xa", 7, "eDP-1")]);
    assert!(s.windows.is_empty());
}

#[test]
fn a_pending_move_is_not_you_moving_it() {
    let mut r = WindowRescue::default();
    observe(&mut r, &DOCKED, &[("0xa", 12, "DP-1")]);
    observe(&mut r, &ALONE, &[("0xa", 12, "eDP-1")]);
    // The next snapshot still shows 12: the move hasn't landed.
    observe(&mut r, &ALONE, &[("0xa", 12, "eDP-1")]);
    assert!(r.away.contains_key("0xa"));
    // Docked before it was ever seen on 2: it still goes home.
    let s = observe(&mut r, &DOCKED, &[("0xa", 12, "eDP-1")]);
    assert_eq!(s.windows, vec![wm("0xa", 12, "DP-1")]);
}

#[test]
fn unknown_homes_are_still_rescued_and_the_first_look_too() {
    // The daemon starts undocked with windows already out of reach.
    let mut r = WindowRescue::default();
    let s = observe(&mut r, &ALONE, &[("0xa", 14, "eDP-1"), ("0xb", 1, "eDP-1")]);
    assert_eq!(s.windows, vec![wm("0xa", 4, "eDP-1")]);
    assert!(r.away.is_empty());
}

#[test]
fn remembered_across_a_restart_and_dropped_when_closed() {
    let away = [(
        "0xa".to_string(),
        Away {
            home: "serial:X".into(),
            slot: 2,
            put: 2,
            seen: true,
        },
    )];
    let mut r = WindowRescue::new(away.clone().into());
    let s = observe(&mut r, &DOCKED, &[("0xa", 2, "eDP-1")]);
    assert_eq!(s.windows, vec![wm("0xa", 12, "DP-1")]);
    let mut r = WindowRescue::new(away.into());
    let s = observe(&mut r, &DOCKED, &[]);
    assert!(s.windows.is_empty() && s.dirty && r.away.is_empty());
}

#[test]
fn the_global_scheme_moves_nothing() {
    let mut r = WindowRescue::default();
    let s = snap(&ALONE, &[("0xa", 12, "eDP-1")]);
    let step = r.observe(&Now {
        snap: &s,
        main: None,
        scheme: &WorkspaceScheme::Global,
        hold: false,
    });
    assert_eq!(step, Step::default());
}

#[test]
fn slots() {
    assert_eq!(slot_of(12, 10), (11, 2));
    assert_eq!(slot_of(10, 10), (1, 10));
    assert_eq!(slot_of(21, 10), (21, 1));
}

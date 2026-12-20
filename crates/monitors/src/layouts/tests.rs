use super::*;
use spectra_core::model::Window;

fn mon(name: &str, x: i32, model: &str, serial: &str, active: i64) -> Monitor {
    Monitor {
        name: name.into(),
        x,
        width: 1920,
        height: 1080,
        active_ws: active,
        model: model.into(),
        serial: serial.into(),
        description: format!("{model} {serial}"),
        ..Monitor::default()
    }
}

fn win(ws: i64, monitor: &str) -> Window {
    Window {
        class: "kitty".into(),
        pid: 1,
        content_type: String::new(),
        workspace: ws,
        monitor: monitor.into(),
        hidden: false,
        ..Default::default()
    }
}

const PANEL: (&str, &str, &str) = ("eDP-1", "0x0BCA", "");

fn laptop(active: i64, windows: &[i64]) -> Snapshot {
    Snapshot {
        monitors: vec![mon(PANEL.0, 0, PANEL.1, PANEL.2, active)],
        windows: windows.iter().map(|w| win(*w, "eDP-1")).collect(),
    }
}

/// Docked: the DELL (on `dp`) with 1 and 2, the panel with 3.
fn docked(dp: &str) -> Snapshot {
    Snapshot {
        monitors: vec![
            mon(PANEL.0, 0, PANEL.1, PANEL.2, 3),
            mon(dp, 1920, "DELL U2723QE", "CN0X1", 1),
        ],
        windows: vec![win(1, dp), win(2, dp), win(3, "eDP-1")],
    }
}

#[test]
fn key_and_name_follow_the_monitors_not_the_ports() {
    let a = docked("DP-1");
    let b = docked("DP-3");
    assert_eq!(key(&a.monitors), key(&b.monitors));
    assert!(key(&a.monitors).contains("serial:CN0X1"));
    assert_eq!(name(&a.monitors), "DELL U2723QE");
    assert_eq!(name(&laptop(1, &[]).monitors), "Built-in");
}

#[test]
fn replug_restores_on_the_new_port_and_counts() {
    let mut t = Tracker::default();
    assert_eq!(t.observe(&docked("DP-1")).moves, []);
    // Unplugged: Hyprland gathers everything on the panel.
    assert_eq!(t.observe(&laptop(1, &[1, 2, 3])).moves, []);
    // Plugged back into another port: 1 and 2 go back to the DELL.
    let mut back = docked("DP-3");
    back.windows = vec![win(1, "eDP-1"), win(2, "eDP-1"), win(3, "eDP-1")];
    back.monitors[1].active_ws = 4;
    let step = t.observe(&back);
    let to = |w| WorkspaceMove {
        workspace: w,
        monitor: "DP-3".into(),
    };
    assert_eq!(step.moves, [to(1), to(2)]);
    let info = t.info(true);
    assert_eq!(info.restored.as_deref(), Some("DELL U2723QE"));
    assert_eq!(info.restored_seq, 1);
    assert_eq!(info.saved.len(), 2);
    assert!(info.saved.iter().any(|s| s.current && s.workspaces == 3));
}

#[test]
fn the_first_set_and_an_unknown_set_are_only_remembered() {
    let mut t = Tracker::new(Store {
        layouts: [(
            key(&docked("DP-1").monitors),
            Layout {
                name: "x".into(),
                workspaces: [(3, "DP-1".into())].into(),
            },
        )]
        .into(),
    });
    // Known, but the first snapshot of the run (a desktop never changes).
    let step = t.observe(&docked("DP-1"));
    assert!(step.moves.is_empty() && step.dirty);
    assert_eq!(t.info(true).restored_seq, 0);
    // A placement change is remembered; the same again is not dirty.
    let mut moved = docked("DP-1");
    moved.windows.push(win(5, "DP-1"));
    assert!(t.observe(&moved).dirty);
    assert!(!t.observe(&moved).dirty);
    assert_eq!(
        t.store.layouts.values().next().unwrap().workspaces[&5],
        "serial:CN0X1"
    );
    // A new set: nothing moves.
    let mut other = docked("DP-1");
    other.monitors[1].serial = "OTHER".into();
    other.monitors[1].description = "DELL OTHER".into();
    assert_eq!(t.observe(&other).moves, []);
}

#[test]
fn nothing_moves_when_everything_is_in_place_or_gone() {
    let mut t = Tracker::default();
    t.observe(&docked("DP-1"));
    t.observe(&laptop(1, &[1]));
    // Back with 1 already on the DELL, 2 and 3 gone (closed while away).
    let back = Snapshot {
        monitors: docked("DP-1").monitors,
        windows: vec![win(1, "DP-1")],
    };
    let step = t.observe(&back);
    assert!(step.moves.is_empty());
    assert_eq!(t.info(true).restored, None);
}

#[test]
fn fallback_monitors_and_specials_are_ignored() {
    let mut t = Tracker::default();
    let gone = Snapshot {
        monitors: vec![mon("FALLBACK", 0, "", "", 1)],
        windows: vec![],
    };
    assert_eq!(t.observe(&gone), Step::default());
    let mut s = docked("DP-1");
    s.windows.push(win(-98, "DP-1"));
    t.observe(&s);
    assert!(
        !t.store
            .layouts
            .values()
            .next()
            .unwrap()
            .workspaces
            .contains_key(&-98)
    );
}

#[test]
fn forget_by_name_key_or_all() {
    let mut t = Tracker::default();
    t.observe(&docked("DP-1"));
    t.observe(&laptop(1, &[1]));
    assert!(t.forget("dell u2723qe"));
    assert!(!t.forget("dell u2723qe"));
    assert!(t.forget(&key(&laptop(1, &[]).monitors)));
    t.observe(&docked("DP-1"));
    assert!(t.forget("all"));
    assert!(t.store.layouts.is_empty());
}

/// The loop: a laptop docked, undocked and docked again moves the DELL's
/// workspaces back, says so in `state.layouts` and keeps `layouts.json`.
#[spectra_core::rt::test]
async fn the_loop_moves_publishes_and_saves() {
    use spectra_core::bus::{Bus, Event};
    use spectra_core::rt::time::timeout;
    use std::time::Duration;
    let dir = tempfile::tempdir().unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let task = spectra_core::rt::spawn(crate::run(
        bus.clone(),
        crate::Config::default(),
        dir.path().join("monitors.json"),
    ));
    bus.publish(Event::WindowsChanged(docked("DP-1")));
    bus.publish(Event::WindowsChanged(laptop(1, &[1, 2, 3])));
    let mut back = docked("DP-1");
    back.windows = vec![win(1, "eDP-1"), win(2, "eDP-1"), win(3, "eDP-1")];
    bus.publish(Event::WindowsChanged(back));
    let (mut moves, mut restored) = (Vec::new(), None);
    let _ = timeout(Duration::from_millis(300), async {
        loop {
            match rx.recv().await.unwrap() {
                Event::MoveWorkspaces(m) => moves = m,
                e => {
                    if let Some(i) = e.part::<LayoutsInfo>() {
                        restored = i.restored.clone();
                    }
                }
            }
        }
    })
    .await;
    assert_eq!(
        moves.iter().map(|m| m.workspace).collect::<Vec<_>>(),
        [1, 2]
    );
    assert_eq!(restored.as_deref(), Some("DELL U2723QE"));
    task.abort();
    let saved: Store = spectra_core::choices::load(&dir.path().join("layouts.json"), "t");
    assert_eq!(saved.layouts.len(), 2);
}

/// A desktop (no panel) keeps nothing unless `layouts = true`.
#[spectra_core::rt::test]
async fn a_desktop_is_left_alone() {
    use spectra_core::bus::{Bus, Event};
    let dir = tempfile::tempdir().unwrap();
    let bus = Bus::new();
    let task = spectra_core::rt::spawn(crate::run(
        bus.clone(),
        crate::Config::default(),
        dir.path().join("monitors.json"),
    ));
    let mut desk = docked("DP-1");
    desk.monitors[0].name = "DP-2".into();
    bus.publish(Event::WindowsChanged(desk));
    spectra_core::rt::time::sleep(std::time::Duration::from_millis(200)).await;
    task.abort();
    assert!(!dir.path().join("layouts.json").exists());
}

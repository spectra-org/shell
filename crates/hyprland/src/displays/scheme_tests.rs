use super::*;

#[test]
fn hyprsplit_ranges_from_the_error_reply() {
    let r = hyprsplit("error: spectra-ws:eDP-1=1-10,DP-1=11-20\n").unwrap();
    assert_eq!(r["eDP-1"], (1, 10));
    assert_eq!(r["DP-1"], (11, 20));
    assert_eq!(hyprsplit("error: spectra-ws:none"), None);
    assert_eq!(hyprsplit("ok"), None);
    assert_eq!(hyprsplit("error: spectra-ws:x=1"), None);
}

#[test]
fn split_monitor_workspaces_by_id() {
    let mons = r#"[{"id":2,"name":"DP-2"},{"id":0,"name":"eDP-1"},{"id":1,"name":"DP-1","disabled":true}]"#;
    let r = split_monitor(r#"{"option":"x","int":5,"set":true}"#, mons).unwrap();
    assert_eq!(r["eDP-1"], (1, 5));
    assert_eq!(r["DP-2"], (6, 10));
    assert!(!r.contains_key("DP-1"));
    assert_eq!(split_monitor("no such option", mons), None);
}

#[test]
fn hyprsplit_first_else_split_else_one_row() {
    let mons = r#"[{"id":0,"name":"eDP-1"}]"#;
    let count = r#"{"int":10}"#;
    assert_eq!(pick(None, None), WorkspaceScheme::Global);
    assert_eq!(
        pick(Some("error: spectra-ws:eDP-1=1-10"), None),
        WorkspaceScheme::PerOutput([("eDP-1".into(), (1, 10))].into())
    );
    assert_eq!(
        pick(Some("error: spectra-ws:none"), Some((count, mons))),
        WorkspaceScheme::PerOutput([("eDP-1".into(), (1, 10))].into())
    );
}

#[test]
fn windows_move_then_their_workspaces() {
    let m = |a: &str, ws, mon: &str| WindowMove {
        address: a.into(),
        workspace: ws,
        monitor: mon.into(),
    };
    let cmds = window_moves(&[
        m("0xa", 2, "eDP-1"),
        m("0xb", 2, "eDP-1"),
        m("0xc", 3, "eDP-1"),
    ]);
    assert_eq!(cmds.len(), 5);
    assert_eq!(
        cmds[0],
        r#"dispatch hl.dsp.window.move({ workspace = "2", window = "address:0xa", follow = false })"#
    );
    assert_eq!(cmds[3], move_workspace(2, "eDP-1"));
    assert_eq!(cmds[4], move_workspace(3, "eDP-1"));
}

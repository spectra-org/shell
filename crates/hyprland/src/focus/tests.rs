use super::*;

fn client(address: &str, pid: i64, class: &str, ws: i64, focus: i64) -> Client {
    Client {
        address: address.into(),
        pid,
        class: class.into(),
        initial_class: class.into(),
        mapped: true,
        workspace: Ws {
            id: Some(ws),
            name: ws.to_string(),
        },
        focus_history_id: focus,
    }
}

fn list() -> Vec<Client> {
    vec![
        client("0xa", 100, "kitty", 1, 0),
        client("0xb", 200, "teams-for-linux", 3, 4),
        client("0xc", 200, "teams-for-linux", 4, 2),
        client("0xd", 300, "org.gnome.Nautilus", 2, 1),
        client("0xe", 400, "Element", 5, 3),
    ]
}

fn s(v: &[&str]) -> Vec<String> {
    v.iter().map(|x| x.to_string()).collect()
}

#[test]
fn pid_wins_and_most_recent_of_several() {
    let l = list();
    // Pid 200 has two windows: the more recently focused (2) wins.
    let c = pick(&l, Some(200), &s(&["kitty"]), &[]).unwrap();
    assert_eq!(c.address, "0xc");
}

#[test]
fn class_from_desktop_entry_case_insensitive() {
    let l = list();
    let c = pick(&l, Some(999), &s(&["org.gnome.Nautilus.desktop"]), &[]).unwrap();
    assert_eq!(c.address, "0xd");
    // StartupWMClass "Element" vs a lowercase app name.
    let c = pick(&l, None, &s(&["", "element"]), &[]).unwrap();
    assert_eq!(c.address, "0xe");
}

#[test]
fn initial_class_matches() {
    let mut l = list();
    l[4].class = "renamed".into();
    let c = pick(&l, None, &s(&["Element"]), &[]).unwrap();
    assert_eq!(c.address, "0xe");
}

#[test]
fn ancestor_after_class() {
    let l = list();
    // A helper process (pid 999) whose parent owns kitty's window.
    let c = pick(&l, Some(999), &s(&["nothing"]), &[500, 100]).unwrap();
    assert_eq!(c.address, "0xa");
    // A class match beats the ancestor.
    let c = pick(&l, Some(999), &s(&["Element"]), &[100]).unwrap();
    assert_eq!(c.address, "0xe");
}

#[test]
fn unmapped_and_unknown_never_match() {
    let mut l = list();
    l[3].mapped = false;
    assert!(pick(&l, Some(300), &s(&["org.gnome.Nautilus"]), &[]).is_none());
    assert!(pick(&l, None, &[], &[]).is_none());
}

#[test]
fn switch_focuses_only() {
    let c = client("0xb", 200, "t", 3, 4);
    let active = Ws {
        id: Some(1),
        name: "1".into(),
    };
    assert_eq!(
        commands(&c, FocusHow::Switch, Some(&active)),
        vec!["dispatch hl.dsp.focus({ window = \"address:0xb\" })"]
    );
    assert!(commands(&c, FocusHow::None, Some(&active)).is_empty());
}

#[test]
fn bring_moves_to_the_active_workspace_first() {
    let c = client("0xb", 200, "t", 3, 4);
    let active = Ws {
        id: Some(1),
        name: "1".into(),
    };
    assert_eq!(
        commands(&c, FocusHow::Bring, Some(&active)),
        vec![
            "dispatch hl.dsp.window.move({ workspace = \"1\", follow = false, window = \"address:0xb\" })",
            "dispatch hl.dsp.focus({ window = \"address:0xb\" })",
        ]
    );
    // Already there, or a special workspace: focus only.
    let here = Ws {
        id: Some(3),
        name: "3".into(),
    };
    assert_eq!(commands(&c, FocusHow::Bring, Some(&here)).len(), 1);
    let special = client("0xs", 1, "t", -98, 0);
    assert_eq!(commands(&special, FocusHow::Bring, Some(&active)).len(), 1);
}

#[test]
fn parses_hyprland_json_without_titles() {
    let json = r#"[{"address":"0x55aa","mapped":true,"hidden":false,"at":[0,0],
        "workspace":{"id":2,"name":"2"},"floating":false,"monitor":0,
        "class":"teams-for-linux","title":"Chat | Anna","initialClass":"teams-for-linux",
        "initialTitle":"x","pid":4242,"focusHistoryID":1}]"#;
    let l = clients(json).unwrap();
    assert_eq!(l[0].address, "0x55aa");
    assert_eq!(l[0].focus_history_id, 1);
    let ws = active_workspace(r#"{"id":7,"name":"7","monitor":"DP-1"}"#).unwrap();
    assert_eq!(ws.id, Some(7));
}

#[test]
fn plan_end_to_end() {
    let json = r#"[{"address":"0x1","mapped":true,"workspace":{"id":2,"name":"2"},
        "class":"Signal","initialClass":"Signal","pid":1,"focusHistoryID":3}]"#;
    let req = FocusRequest {
        pid: None,
        classes: s(&["signal"]),
        how: FocusHow::Bring,
    };
    assert_eq!(
        plan(&req, json, r#"{"id":5,"name":"5"}"#).unwrap(),
        vec![
            "dispatch hl.dsp.window.move({ workspace = \"5\", follow = false, window = \"address:0x1\" })",
            "dispatch hl.dsp.focus({ window = \"address:0x1\" })",
        ]
    );
    let none = FocusRequest {
        classes: s(&["nope"]),
        ..req
    };
    assert!(plan(&none, json, "{}").unwrap().is_empty());
}

#[test]
fn stat_parent_parsed() {
    assert_eq!(parent_of("123 (a (b) c) S 45 123 123 0"), Some(45));
    assert_eq!(parent_of("garbage"), None);
    // Our own parent is found (a real /proc).
    let me = std::process::id();
    assert!(!ancestors(me).is_empty() || std::os::unix::process::parent_id() <= 1);
}

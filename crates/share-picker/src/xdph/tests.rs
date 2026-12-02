use super::*;

// Strings as xdph 1.5.0 builds them (buildOutputList, buildWindowList,
// buildWorkspaceList).
const OUTPUTS: &str = "4:DP-1:0:0:3440:1440;4:DP-3:3440:0:2560:1440;";
const WINDOWS: &str = "11[HC>]kitty[HT>]~/x [HE>]94558112345680[HA>]\
                       22[HC>]zen[HT>]Pull request #42 · spectra[HE>]0[HA>]";
const WORKSPACES: &str =
    "7[HN>]1:1[HM>]1:4:DP-1[HE>]9[HN>]13:special:music[HM>]2:4:DP-14:DP-3[HE>]";

fn lists() -> Lists {
    Lists {
        outputs: parse_outputs(OUTPUTS),
        windows: parse_windows(WINDOWS),
        workspaces: parse_workspaces(WORKSPACES),
    }
}

#[test]
fn parses_outputs() {
    let o = parse_outputs(OUTPUTS);
    assert_eq!(o.len(), 2);
    assert_eq!(
        o[1],
        Output {
            name: "DP-3".into(),
            x: 3440,
            y: 0,
            w: 2560,
            h: 1440
        }
    );
    // Negative positions, a name with the separators in it (length-prefixed).
    let o = parse_outputs("5:a:b;c:-1920:-10:1920:1080;");
    assert_eq!(o[0].name, "a:b;c");
    assert_eq!((o[0].x, o[0].y), (-1920, -10));
}

#[test]
fn parses_windows_without_keeping_titles() {
    let w = parse_windows(WINDOWS);
    assert_eq!(
        w,
        vec![
            Window {
                handle: 11,
                address: 94558112345680
            },
            Window {
                handle: 22,
                address: 0
            }
        ]
    );
}

#[test]
fn parses_workspaces() {
    let w = parse_workspaces(WORKSPACES);
    assert_eq!(w.len(), 2);
    assert_eq!(w[0].id, 7);
    assert_eq!(w[0].name, "1");
    assert_eq!(w[1].name, "special:music");
    assert_eq!(w[1].outputs, vec!["DP-1".to_string(), "DP-3".to_string()]);
}

#[test]
fn malformed_input_keeps_what_came_before() {
    assert!(parse_outputs("").is_empty());
    assert!(parse_outputs("garbage").is_empty());
    assert_eq!(parse_outputs("4:DP-1:0:0:10:10;9:DP-2:0:0:10:10;").len(), 1);
    assert_eq!(parse_outputs("4:DP-1:0:0:10:10;4:DP-2:0:0:0:10;").len(), 1);
    assert_eq!(parse_outputs("4:DP-1:0:0:x:10;").len(), 0);
    assert_eq!(parse_outputs("99:DP-1;").len(), 0);
    assert_eq!(parse_windows("1[HC>]a[HT>]b[HE>]2[HA>]x[HC>]").len(), 1);
    assert!(parse_windows("1[HC>]a[HT>]b").is_empty());
    assert!(parse_windows("-1[HC>]a[HT>]b[HE>]2[HA>]").is_empty());
    assert!(parse_workspaces("0[HN>]1:1[HM>]0:[HE>]").is_empty());
    assert!(parse_workspaces("3[HN>]1:1[HM>]2:4:DP-1[HE>]").is_empty());
    assert_eq!(parse_workspaces("3[HN>]1:1[HM>]0:[HE>]junk").len(), 1);
    // Multi-byte names: lengths are bytes.
    assert_eq!(parse_workspaces("3[HN>]2:é[HM>]0:[HE>]")[0].name, "é");
    assert!(parse_workspaces("3[HN>]1:é[HM>]0:[HE>]").is_empty());
}

#[test]
fn formats_each_kind() {
    let l = lists();
    let line = |json: &str| {
        Choice::parse(json)
            .and_then(|c| c.check(&l))
            .map(|s| s.line())
    };
    assert_eq!(
        line(r#"{"kind":"screen","output":"DP-1","restore":true}"#).as_deref(),
        Some("[SELECTION]r/screen:DP-1\n")
    );
    assert_eq!(
        line(r#"{"kind":"window","handle":22}"#).as_deref(),
        Some("[SELECTION]/window:22\n")
    );
    assert_eq!(
        line(r#"{"kind":"workspace","id":9,"restore":false}"#).as_deref(),
        Some("[SELECTION]/workspace-id:9\n")
    );
    assert_eq!(
        line(r#"{"kind":"region","output":"DP-3","x":10,"y":20,"w":640,"h":360,"restore":true}"#)
            .as_deref(),
        Some("[SELECTION]r/region:DP-3@10,20,640,360\n")
    );
}

#[test]
fn refuses_what_was_not_offered() {
    let l = lists();
    let ok = |json: &str| Choice::parse(json).and_then(|c| c.check(&l)).is_some();
    assert!(!ok(r#"{"kind":"screen","output":"HDMI-A-1"}"#));
    assert!(!ok(r#"{"kind":"window","handle":33}"#));
    assert!(!ok(r#"{"kind":"workspace","id":8}"#));
    // Regions: inside their output only, never empty.
    assert!(ok(
        r#"{"kind":"region","output":"DP-1","x":0,"y":0,"w":3440,"h":1440}"#
    ));
    assert!(!ok(
        r#"{"kind":"region","output":"DP-1","x":1,"y":0,"w":3440,"h":1440}"#
    ));
    assert!(!ok(
        r#"{"kind":"region","output":"DP-1","x":0,"y":0,"w":0,"h":10}"#
    ));
    assert!(!ok(
        r#"{"kind":"region","output":"DP-2","x":0,"y":0,"w":1,"h":1}"#
    ));
    // Malformed answers.
    for bad in [
        "",
        "cancel",
        "{}",
        r#"{"kind":"screen"}"#,
        r#"{"kind":"window","handle":-1}"#,
        r#"{"kind":"region","output":"DP-1","x":-5,"y":0,"w":10,"h":10}"#,
        r#"{"kind":"screen","output":"DP-1","extra":1}"#,
    ] {
        assert!(Choice::parse(bad).is_none(), "{bad}");
    }
}

#[test]
fn an_empty_environment_offers_nothing() {
    let l = Lists::default();
    assert!(
        Choice::parse(r#"{"kind":"screen","output":"DP-1"}"#)
            .unwrap()
            .check(&l)
            .is_none()
    );
}

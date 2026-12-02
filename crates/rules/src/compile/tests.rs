use super::*;
use crate::testkit::{registry, source};

#[test]
fn presets_by_default() {
    let (r, m, ru) = source("");
    let c = compile(
        Source {
            reactions: &r,
            modes: &m,
            rules: &ru,
            share: &Default::default(),
            user: &[],
        },
        registry(),
    );
    let names: Vec<_> = c.modes.iter().map(|m| m.mode.name().to_string()).collect();
    assert_eq!(
        names,
        ["gaming", "sharing", "privacy", "share-override", "locked"]
    );
    assert!(c.privacy.is_empty(), "{:?}", c.privacy);
    assert_eq!(c.warnings, Vec::<String>::new());
    let gaming = &c.modes[0];
    assert_eq!(gaming.def.set["stats.panel"], Value::Bool(true));
    assert_eq!(
        gaming.def.set["idle.hold"],
        Value::Bool(true),
        "from the sugar"
    );
    assert_eq!(gaming.set_sources["idle.hold"], "config: idle.except_modes");
    assert!(!c.modes[4].def.manual, "locked is never by hand");
    assert!(c.modes[2].def.hidden, "privacy is not in state.modes");
}

#[test]
fn a_config_mode_changes_a_preset_key_by_key() {
    let (r, m, ru) = source(
        r#"
[modes.gaming]
priority = 5
set = { "stats.panel" = false }
[modes.meeting]
icon = "groups"
active_while = { any = [{ mode = "sharing" }, "game.active"] }
"#,
    );
    let c = compile(
        Source {
            reactions: &r,
            modes: &m,
            rules: &ru,
            share: &Default::default(),
            user: &[],
        },
        registry(),
    );
    let g = &c.modes[0];
    assert_eq!(
        (g.def.priority, g.def.label.as_deref()),
        (5, Some("Gaming"))
    );
    assert_eq!(g.def.set["stats.panel"], Value::Bool(false));
    assert_eq!(g.source, "preset gaming + config");
    assert_eq!(c.modes[5].mode, Mode::User("meeting".into()));
    assert_eq!(c.modes[5].source, "config");
    assert_eq!(c.warnings, Vec::<String>::new());
}

#[test]
fn bad_entries_are_left_out_with_a_warning() {
    let (r, m, ru) = source(
        r#"
[reactions]
presets = ["gaming", "nope"]
[modes.a]
active_while = "no.such"
[modes.b]
set = { "stats.panel" = "yes", "x.y" = 1 }
on_start = [{ "media.pause" = { restore = "x" } }, { "mode.on" = "a" }]
[modes.c]
prio = 1

[[rules]]
name = "ok"
on = { "mode.start" = "b" }
then = [{ notify = { title = "hi" } }]
[[rules]]
name = "ok"
on = "daemon.start"
then = []
[[rules]]
name = "bad-trigger"
on = "nope.go"
then = []
[[rules]]
name = "bad-run"
on = "daemon.start"
then = [{ run = { program = "x", timeout_ms = 0 } }]
[[rules]]
on = "daemon.start"
then = []
"#,
    );
    let c = compile(
        Source {
            reactions: &r,
            modes: &m,
            rules: &ru,
            share: &Default::default(),
            user: &[],
        },
        registry(),
    );
    let names: Vec<_> = c.modes.iter().map(|m| m.mode.name()).collect();
    assert_eq!(names, ["gaming", "b"]);
    assert!(c.modes[1].def.set.is_empty());
    assert_eq!(c.modes[1].def.on_start.len(), 1);
    assert_eq!(c.rules.len(), 1);
    let w = c.warnings.join("\n");
    for want in [
        "no preset \"nope\"",
        "modes.a.active_while: unknown condition \"no.such\"",
        "modes.b.set: stats.panel:",
        "unknown setting \"x.y\"",
        "modes.b.on_start: media.pause:",
        "modes.c: unknown field `prio`",
        "came before",
        "unknown trigger \"nope.go\"",
        "timeout_ms must be 1-600000",
        "missing field `name`",
    ] {
        assert!(w.contains(want), "{want:?} not in:\n{w}");
    }
    // Names resolved at runtime are notes, never warnings (127, you).
    let n = c.notes.join("\n");
    assert!(
        n.contains("mode \"a\" is not defined; resolved at runtime"),
        "{n}"
    );
    assert!(
        n.contains("config: idle.except_modes: mode \"sharing\" is not defined"),
        "{n}"
    );
}

#[test]
fn equal_priority_conflicts_are_noted() {
    let (r, m, ru) = source(
        r#"
[modes.a]
set = { "stats.panel" = true }
[modes.b]
set = { "stats.panel" = false }
"#,
    );
    let c = compile(
        Source {
            reactions: &r,
            modes: &m,
            rules: &ru,
            share: &Default::default(),
            user: &[],
        },
        registry(),
    );
    assert_eq!(c.notes.len(), 1, "{:?}", c.notes);
    assert!(c.notes[0].contains("b wins"));
}

fn compiled(toml: &str) -> Compiled {
    let (r, m, ru) = source(toml);
    compile(
        Source {
            reactions: &r,
            modes: &m,
            rules: &ru,
            share: &Default::default(),
            user: &[],
        },
        registry(),
    )
}

#[test]
fn weakening_the_share_privacy_is_a_privacy_warning() {
    let c = compiled(
        r#"
[modes.privacy]
set = { "privacy.music" = false }
[modes.party]
priority = 200
set = { "privacy.notifications" = false }
[modes.quiet]
set = { "privacy.lock" = false }
"#,
    );
    let p = c.privacy.join("\n");
    assert!(
        p.contains("modes.privacy sets privacy.music = false"),
        "{p}"
    );
    assert!(
        p.contains("mode party (priority 200) sets privacy.notifications"),
        "{p}"
    );
    assert!(!p.contains("quiet"), "priority 0 cannot outrank: {p}");
    let c = compiled("[reactions]\npresets = [\"gaming\"]");
    assert!(
        c.privacy[0].contains("the sharing preset is off"),
        "{:?}",
        c.privacy
    );
}

/// The user's rules.d adds; the config's names are locked (127, you).
#[test]
fn user_files_add_but_never_replace_config() {
    let (r, m, ru) =
        source("[modes.meeting]\n[[rules]]\nname = \"a\"\non = \"daemon.start\"\nthen = []");
    let file = |t: &str| toml::from_str::<crate::user::UserFile>(t).unwrap();
    let user = vec![(
        "/r/x.toml".to_string(),
        file(
            "[modes.meeting]\npriority = 9\n[modes.focus]\n[modes.gaming]\n[[rules]]\nname = \"a\"\non = \"daemon.start\"\nthen = []\n[[rules]]\nname = \"b\"\non = \"daemon.start\"\nthen = []",
        ),
    )];
    let c = compile(
        Source {
            reactions: &r,
            modes: &m,
            rules: &ru,
            share: &Default::default(),
            user: &user,
        },
        registry(),
    );
    let w = c.warnings.join("\n");
    for want in [
        "/r/x.toml: modes.meeting is managed by config",
        "/r/x.toml: modes.gaming is managed by config",
        "/r/x.toml: rules[0] \"a\" is managed by config",
    ] {
        assert!(w.contains(want), "{want:?} not in:\n{w}");
    }
    let meeting = c.modes.iter().find(|m| m.mode.name() == "meeting").unwrap();
    assert_eq!(
        (meeting.def.priority, meeting.source.as_str()),
        (0, "config")
    );
    let focus = c.modes.iter().find(|m| m.mode.name() == "focus").unwrap();
    assert_eq!(focus.source, "user: /r/x.toml");
    let names: Vec<_> = c
        .rules
        .iter()
        .map(|r| (r.rule.name.as_str(), r.source.as_str()))
        .collect();
    assert_eq!(names, [("a", "config"), ("b", "user: /r/x.toml")]);
}

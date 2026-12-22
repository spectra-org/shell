//! The process plugin protocol, api 1 (docs/plugins/protocol.md): one JSON
//! object per line on the plugin's stdin and stdout, `type` says which.
//! Unknown types and fields are ignored, so a minor adds them freely.

use serde_json::Value;
use spectra_core::model::MenuRow;

use super::wire::{Button, Direction, Row, ToPlugin};
use crate::command::line::{self, Line, Parsed};

/// The api this Spectra speaks: major, minor.
pub const API: (u32, u32) = (1, 2);

/// The api as `welcome` and `SPECTRA_PLUGIN_API` give it.
pub fn api() -> String {
    format!("{}.{}", API.0, API.1)
}

/// An `api` value: `1`, `"1"` or `"1.2"`.
pub fn parse_api(v: &Value) -> Option<(u32, u32)> {
    match v {
        Value::Number(n) => Some((u32::try_from(n.as_u64()?).ok()?, 0)),
        Value::String(s) => {
            let (maj, min) = s.split_once('.').unwrap_or((s, "0"));
            Some((maj.trim().parse().ok()?, min.trim().parse().ok()?))
        }
        _ => None,
    }
}

/// `None`: this Spectra speaks it; else why not.
pub fn incompatible(want: (u32, u32)) -> Option<String> {
    (want.0 != API.0 || want.1 > API.1).then(|| {
        format!(
            "needs api {}.{}; this Spectra speaks {}",
            want.0,
            want.1,
            api()
        )
    })
}

/// A line from the plugin.
#[derive(Clone, Debug, PartialEq)]
pub enum In {
    Hello {
        name: String,
        version: String,
        /// `None`: missing or unreadable.
        api: Option<(u32, u32)>,
        /// The clicks it answers; `None`: all of them.
        actions: Option<Vec<String>>,
    },
    State {
        line: Line,
        private: bool,
    },
    Menu {
        rows: Vec<MenuRow>,
        ids: Vec<String>,
    },
    Notify {
        summary: String,
        body: String,
    },
    Log(String),
    /// `ok = false` shows `reason` as a warning while it runs; `true` clears it.
    Health {
        ok: bool,
        reason: String,
    },
    /// Its launcher commands (the `commands` message, as sent).
    Commands(Value),
    /// A type this Spectra doesn't know (a later minor): ignored.
    Unknown(String),
    /// Not a message: the reason, for the log.
    Bad(String),
}

fn str_of(v: &Value, k: &str) -> String {
    v.get(k)
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_string()
}

pub fn parse(text: &str) -> In {
    let v: Value = match serde_json::from_str(text.trim()) {
        Ok(v @ Value::Object(_)) => v,
        Ok(_) => return In::Bad("not a JSON object".into()),
        Err(e) => return In::Bad(format!("not JSON: {e}")),
    };
    let ty = str_of(&v, "type");
    match ty.as_str() {
        "hello" => In::Hello {
            name: str_of(&v, "name"),
            version: str_of(&v, "version"),
            api: v.get("api").and_then(parse_api),
            actions: v
                .get("actions")
                .and_then(|a| serde_json::from_value(a.clone()).ok()),
        },
        "state" => match line::parse(text) {
            Parsed::Value(line) => In::State {
                line,
                private: v.get("private").and_then(Value::as_bool).unwrap_or(false),
            },
            Parsed::Bad(why) => In::Bad(why),
            _ => In::State {
                line: Line::default(),
                private: false,
            },
        },
        "menu" => {
            let raw: Vec<Row> = match v.get("rows").map(|r| serde_json::from_value(r.clone())) {
                Some(Ok(r)) => r,
                Some(Err(e)) => return In::Bad(format!("menu rows: {e}")),
                None => Vec::new(),
            };
            let ids = raw.iter().map(|r| r.id.clone()).collect();
            let rows = raw
                .into_iter()
                .map(|r| MenuRow {
                    label: r.label,
                    sub: r.sub,
                    icon: r.icon,
                    checked: r.checked,
                })
                .collect();
            In::Menu { rows, ids }
        }
        "notify" => In::Notify {
            summary: str_of(&v, "summary"),
            body: str_of(&v, "body"),
        },
        "log" => In::Log(str_of(&v, "text")),
        "health" => In::Health {
            ok: v.get("ok").and_then(Value::as_bool).unwrap_or(true),
            reason: str_of(&v, "reason"),
        },
        "commands" => In::Commands(v),
        "" => In::Bad("no type".into()),
        other => In::Unknown(other.to_string()),
    }
}

/// A line to the plugin.
#[derive(Clone, Debug, PartialEq)]
pub enum Msg {
    Welcome {
        settings: Value,
        sharing: bool,
    },
    /// `left`, `right` or `middle`.
    Click(&'static str),
    /// `up` or `down`.
    Scroll(&'static str),
    /// Its popout opened: a chance to send a fresh `menu`.
    Open,
    Pick(String),
    /// A message from the plugin's look (`plugin.send`).
    Message(Value),
    /// A launcher command picked (or its keybind).
    Command(String),
    /// Its window shown or closed.
    Window(bool),
    Sharing(bool),
    Settings(Value),
    Stop,
}

impl Msg {
    pub fn line(&self) -> String {
        let m = match self {
            Msg::Welcome { settings, sharing } => ToPlugin::Welcome {
                api: api(),
                settings: settings.clone(),
                sharing: *sharing,
            },
            Msg::Click(b) => ToPlugin::Click {
                button: match *b {
                    "right" => Button::Right,
                    "middle" => Button::Middle,
                    _ => Button::Left,
                },
            },
            Msg::Scroll(d) => ToPlugin::Scroll {
                direction: if *d == "down" {
                    Direction::Down
                } else {
                    Direction::Up
                },
            },
            Msg::Open => ToPlugin::Open,
            Msg::Pick(id) => ToPlugin::Pick { id: id.clone() },
            Msg::Message(data) => ToPlugin::Message { data: data.clone() },
            Msg::Command(id) => ToPlugin::Command { id: id.clone() },
            Msg::Window(open) => ToPlugin::Window { open: *open },
            Msg::Sharing(on) => ToPlugin::Sharing { on: *on },
            Msg::Settings(s) => ToPlugin::Settings {
                settings: s.clone(),
            },
            Msg::Stop => ToPlugin::Stop,
        };
        serde_json::to_string(&m).unwrap_or_default()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn api_versions() {
        assert_eq!(parse_api(&json!(1)), Some((1, 0)));
        assert_eq!(parse_api(&json!("1.2")), Some((1, 2)));
        assert_eq!(parse_api(&json!("x")), None);
        assert_eq!(incompatible((1, 0)), None);
        assert_eq!(incompatible((1, 1)), None);
        assert_eq!(incompatible((1, 2)), None);
        assert!(incompatible((1, 3)).unwrap().contains("needs api 1.3"));
        assert!(incompatible((2, 0)).is_some());
    }

    #[test]
    fn messages_in() {
        let h = parse(r#"{"type":"hello","name":"vpn","version":"0.1","api":"1","later":true}"#);
        assert_eq!(
            h,
            In::Hello {
                name: "vpn".into(),
                version: "0.1".into(),
                api: Some((1, 0)),
                actions: None
            }
        );
        let In::State { line, private } =
            parse(r#"{"type":"state","text":"home","alt":"h","state":"busy","private":true}"#)
        else {
            panic!()
        };
        assert_eq!(
            (line.text.as_str(), line.alt.as_str(), private),
            ("home", "h", true)
        );
        let In::Menu { rows, ids } = parse(
            r#"{"type":"menu","rows":[{"id":"a","label":"Home","checked":true},{"id":"b","label":"Work","x":1}]}"#,
        ) else {
            panic!()
        };
        assert_eq!(ids, ["a", "b"]);
        assert!(rows[0].checked && rows[1].label == "Work");
        assert_eq!(
            parse(r#"{"type":"later_thing"}"#),
            In::Unknown("later_thing".into())
        );
        assert!(matches!(parse("{oops"), In::Bad(_)));
        assert!(matches!(parse("[1]"), In::Bad(_)));
        assert_eq!(
            parse(r#"{"type":"health","ok":false,"reason":"no nmcli"}"#),
            In::Health {
                ok: false,
                reason: "no nmcli".into()
            }
        );
    }

    #[test]
    fn messages_out() {
        let w = Msg::Welcome {
            settings: json!({"max": 5}),
            sharing: true,
        }
        .line();
        let v: Value = serde_json::from_str(&w).unwrap();
        assert_eq!(v["type"], "welcome");
        assert_eq!(v["api"], "1.2");
        assert_eq!(v["settings"]["max"], 5);
        assert_eq!(v["sharing"], true);
        assert_eq!(Msg::Pick("b".into()).line(), r#"{"type":"pick","id":"b"}"#);
        assert_eq!(
            Msg::Message(json!({"open": "/"})).line(),
            r#"{"type":"message","data":{"open":"/"}}"#
        );
        assert_eq!(
            Msg::Click("middle").line(),
            r#"{"type":"click","button":"middle"}"#
        );
        assert_eq!(
            Msg::Scroll("down").line(),
            r#"{"type":"scroll","direction":"down"}"#
        );
    }

    /// The documented messages (wire.rs, the schema) are what `parse` reads.
    #[test]
    fn wire_types_parse() {
        use super::super::wire::{FromPlugin, Level};
        let line = |m: FromPlugin| parse(&serde_json::to_string(&m).unwrap());
        assert!(matches!(
            line(FromPlugin::Hello {
                name: "vpn".into(),
                version: "1".into(),
                api: serde_json::json!("1.0"),
                actions: Some(vec!["click".into()]),
            }),
            In::Hello { api: Some((1, 0)), actions: Some(a), .. } if a == ["click"]
        ));
        let In::State { line: l, private } = line(FromPlugin::State {
            text: "Home".into(),
            alt: "H".into(),
            icon: "vpn_lock".into(),
            tooltip: "t".into(),
            state: Some(Level::Busy),
            class: vec![],
            percentage: Some(40),
            private: true,
            data: serde_json::json!({"mounts": 2}),
        }) else {
            panic!()
        };
        assert_eq!(
            (l.text.as_str(), l.percentage, private),
            ("Home", Some(40), true)
        );
        assert_eq!(l.state, spectra_core::model::ModuleState::Busy);
        assert_eq!(l.data["mounts"], 2);
        let In::Menu { rows, ids } = line(FromPlugin::Menu {
            rows: vec![Row {
                id: "a".into(),
                label: "A".into(),
                checked: true,
                ..Default::default()
            }],
        }) else {
            panic!()
        };
        assert_eq!((ids[0].as_str(), rows[0].checked), ("a", true));
        assert_eq!(
            line(FromPlugin::Notify {
                summary: "s".into(),
                body: "b".into()
            }),
            In::Notify {
                summary: "s".into(),
                body: "b".into()
            }
        );
        assert_eq!(
            line(FromPlugin::Log { text: "x".into() }),
            In::Log("x".into())
        );
        assert_eq!(
            line(FromPlugin::Health {
                ok: false,
                reason: "r".into()
            }),
            In::Health {
                ok: false,
                reason: "r".into()
            }
        );
    }

    #[test]
    fn schema_has_both_directions() {
        let s = super::super::wire::schema();
        assert_eq!(s["api"], "1.2");
        let text = s.to_string();
        for t in [
            "hello", "state", "menu", "notify", "health", "welcome", "pick", "message", "stop",
        ] {
            assert!(text.contains(&format!("\"{t}\"")), "{t}");
        }
    }
}

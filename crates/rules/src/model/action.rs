//! Triggers and actions: the core's (`mode.*`, `run`, `notify`, `delay`)
//! and the features' (`{ "<feature>.<name>" = params }`).

use std::collections::BTreeMap;
use std::path::PathBuf;

use serde::{Deserialize, Serialize};
use serde_json::Value;
use spectra_core::model::{Manual, Mode};

use super::{kind_value, one_key};

/// What a rule starts on.
#[derive(Clone, Debug, PartialEq)]
pub struct Trigger {
    pub kind: String,
    pub params: Value,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Action {
    /// `mode.on` / `mode.off` / `mode.auto`: as `spectra mode <m> on|off|auto`.
    ModeSet {
        mode: Mode,
        to: Manual,
    },
    Run(Command),
    /// A notification from Spectra.
    Notify {
        title: String,
        body: Option<String>,
    },
    Delay {
        ms: u32,
    },
    /// A feature's action (`media.pause` …).
    Feature {
        kind: String,
        params: Value,
    },
}

/// `run`: a program started directly (no shell), never blocking the daemon.
#[derive(Clone, Debug, PartialEq, Deserialize, Serialize, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct Command {
    /// The program, looked up in PATH.
    pub program: String,
    #[serde(default)]
    pub args: Vec<String>,
    /// Added to the daemon's environment (with SPECTRA_RULE, SPECTRA_TRIGGER
    /// and SPECTRA_EVENT, the trigger's data as JSON).
    #[serde(default)]
    pub env: BTreeMap<String, String>,
    /// The working directory; unset: the daemon's.
    #[serde(default)]
    pub cwd: Option<PathBuf>,
    /// Killed (with its process group) after this long, in ms.
    #[serde(default = "timeout_ms")]
    #[schemars(range(min = 1, max = 600_000))]
    pub timeout_ms: u32,
    /// The rule's next action waits for it to end.
    #[serde(default)]
    pub wait: bool,
}

fn timeout_ms() -> u32 {
    10_000
}

impl Trigger {
    pub fn from_value(v: &Value) -> Result<Trigger, String> {
        let (kind, params) = one_key(v, "trigger")?;
        Ok(Trigger { kind, params })
    }
}

fn string(p: &Value, what: &str) -> Result<String, String> {
    p.as_str()
        .map(str::to_string)
        .ok_or_else(|| format!("{what}: expected a string, got {p}"))
}

impl Action {
    pub fn from_value(v: &Value) -> Result<Action, String> {
        let (k, p) = one_key(v, "action")?;
        let to = match k.as_str() {
            "mode.on" => Some(Manual::On),
            "mode.off" => Some(Manual::Off),
            "mode.auto" => Some(Manual::Auto),
            _ => None,
        };
        if let Some(to) = to {
            let mode = Mode::parse(&string(&p, &k)?).map_err(|e| format!("{k}: {e}"))?;
            return Ok(Action::ModeSet { mode, to });
        }
        Ok(match k.as_str() {
            "run" => Action::Run(Command::deserialize(&p).map_err(|e| format!("run: {e}"))?),
            "notify" => {
                #[derive(Deserialize)]
                #[serde(deny_unknown_fields)]
                struct N {
                    title: String,
                    body: Option<String>,
                }
                let n = N::deserialize(&p).map_err(|e| format!("notify: {e}"))?;
                Action::Notify {
                    title: n.title,
                    body: n.body,
                }
            }
            "delay" => {
                let ms = p
                    .as_u64()
                    .or_else(|| p.get("ms").and_then(Value::as_u64))
                    .filter(|ms| *ms <= 3_600_000)
                    .ok_or_else(|| format!("delay: expected ms (0-3600000), got {p}"))?;
                Action::Delay { ms: ms as u32 }
            }
            _ => Action::Feature { kind: k, params: p },
        })
    }

    pub fn to_value(&self) -> Value {
        match self {
            Action::ModeSet { mode, to } => {
                let k = match to {
                    Manual::On => "mode.on",
                    Manual::Off => "mode.off",
                    Manual::Auto => "mode.auto",
                };
                serde_json::json!({ k: mode.name() })
            }
            Action::Run(c) => serde_json::json!({ "run": c }),
            Action::Notify { title, body } => {
                serde_json::json!({ "notify": { "title": title, "body": body } })
            }
            Action::Delay { ms } => serde_json::json!({ "delay": ms }),
            Action::Feature { kind, params } => kind_value(kind, params),
        }
    }

    /// Its kind, as `rules list` and the log name it.
    pub fn kind(&self) -> &str {
        match self {
            Action::ModeSet { to: Manual::On, .. } => "mode.on",
            Action::ModeSet {
                to: Manual::Off, ..
            } => "mode.off",
            Action::ModeSet { .. } => "mode.auto",
            Action::Run(_) => "run",
            Action::Notify { .. } => "notify",
            Action::Delay { .. } => "delay",
            Action::Feature { kind, .. } => kind,
        }
    }
}

macro_rules! via_value {
    ($t:ty, $name:literal, $doc:literal) => {
        impl<'de> Deserialize<'de> for $t {
            fn deserialize<D: serde::Deserializer<'de>>(d: D) -> Result<Self, D::Error> {
                <$t>::from_value(&Value::deserialize(d)?).map_err(serde::de::Error::custom)
            }
        }

        impl schemars::JsonSchema for $t {
            fn schema_name() -> std::borrow::Cow<'static, str> {
                $name.into()
            }

            fn json_schema(_: &mut schemars::SchemaGenerator) -> schemars::Schema {
                schemars::json_schema!({ "description": $doc, "type": ["string", "object"] })
            }
        }
    };
}

via_value!(
    Trigger,
    "Trigger",
    "A trigger: a kind name (`\"daemon.start\"`) or a table with one key, the kind, and its params (`{ \"mode.start\" = \"meeting\" }`). `spectra rules list --kinds` lists the kinds."
);
via_value!(
    Action,
    "Action",
    "An action: a table with one key: `mode.on`/`mode.off`/`mode.auto` (a mode name), `run` (a command), `notify` ({ title, body }), `delay` (ms) or a feature's kind with its params. `spectra rules list --kinds` lists the kinds."
);

impl Serialize for Trigger {
    fn serialize<S: serde::Serializer>(&self, s: S) -> Result<S::Ok, S::Error> {
        kind_value(&self.kind, &self.params).serialize(s)
    }
}

impl Serialize for Action {
    fn serialize<S: serde::Serializer>(&self, s: S) -> Result<S::Ok, S::Error> {
        self.to_value().serialize(s)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn parses_actions() {
        let a = |v| Action::from_value(&v);
        assert_eq!(
            a(json!({"mode.on": "meeting"})).unwrap(),
            Action::ModeSet {
                mode: Mode::User("meeting".into()),
                to: Manual::On
            }
        );
        let Action::Run(c) = a(json!({"run": {"program": "obs-cmd", "args": ["scene"]}})).unwrap()
        else {
            panic!()
        };
        assert_eq!((c.timeout_ms, c.wait, c.args.len()), (10_000, false, 1));
        assert_eq!(a(json!({"delay": 500})).unwrap(), Action::Delay { ms: 500 });
        assert_eq!(
            a(json!({"delay": {"ms": 5}})).unwrap(),
            Action::Delay { ms: 5 }
        );
        assert_eq!(
            a(json!({"media.pause": {"restore": true}})).unwrap().kind(),
            "media.pause"
        );
        for v in [
            json!({"mode.on": 3}),
            json!({"run": {"program": "x", "shell": "sh -c"}}),
            json!({"notify": {}}),
            json!({"delay": -1}),
        ] {
            assert!(a(v.clone()).is_err(), "{v}");
        }
        for v in [
            json!({"mode.off": "gaming"}),
            json!({"run": {"program": "x"}}),
            json!("x.go"),
            json!({"notify": {"title": "t"}}),
        ] {
            let x = a(v).unwrap();
            assert_eq!(a(x.to_value()).unwrap(), x, "round trip");
        }
    }

    #[test]
    fn triggers_bare_or_with_params() {
        let t = Trigger::from_value(&json!("daemon.start")).unwrap();
        assert_eq!(
            (t.kind.as_str(), t.params.is_null()),
            ("daemon.start", true)
        );
        let t = Trigger::from_value(&json!({"mode.start": "meeting"})).unwrap();
        assert_eq!(t.params, json!("meeting"));
        assert_eq!(
            serde_json::to_value(&t).unwrap(),
            json!({"mode.start": "meeting"})
        );
    }
}

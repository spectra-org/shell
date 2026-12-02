//! Conditions: the core's (`mode`, `not`, `any`, `all`, `time`, `days`)
//! and the features' (`{ "<feature>.<name>" = params }`).

use serde::{Deserialize, Serialize};
use serde_json::Value;
use spectra_core::model::Mode;

use super::time::{Endpoint, parse_window};
use super::{kind_value, one_key};

#[derive(Clone, Debug, PartialEq)]
pub enum Cond {
    /// The mode is on.
    Mode(Mode),
    Not(Box<Cond>),
    Any(Vec<Cond>),
    All(Vec<Cond>),
    /// The local time is in `[from, to)`; `to` before `from` spans midnight.
    Time {
        from: Endpoint,
        to: Endpoint,
    },
    /// Today is one of these.
    Days(Vec<Weekday>),
    /// A feature's condition (`game.active`, `lock.locked` …).
    Feature {
        kind: String,
        params: Value,
    },
}

/// A local time of day, `"HH:MM"`, as minutes after midnight.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub struct Clock(pub u16);

#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum Weekday {
    Mon,
    Tue,
    Wed,
    Thu,
    Fri,
    Sat,
    Sun,
}

impl Weekday {
    /// Monday = 0.
    pub fn from_monday(n: u32) -> Weekday {
        [
            Weekday::Mon,
            Weekday::Tue,
            Weekday::Wed,
            Weekday::Thu,
            Weekday::Fri,
            Weekday::Sat,
            Weekday::Sun,
        ][(n % 7) as usize]
    }
}

impl Clock {
    pub fn parse(s: &str) -> Result<Clock, String> {
        let bad = || format!("a time is \"HH:MM\", got {s:?}");
        let (h, m) = s.split_once(':').ok_or_else(bad)?;
        let (h, m): (u16, u16) = (h.parse().map_err(|_| bad())?, m.parse().map_err(|_| bad())?);
        if h > 23 || m > 59 {
            return Err(bad());
        }
        Ok(Clock(h * 60 + m))
    }
}

impl std::fmt::Display for Clock {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{:02}:{:02}", self.0 / 60, self.0 % 60)
    }
}

fn list(v: &Value, what: &str) -> Result<Vec<Value>, String> {
    v.as_array()
        .cloned()
        .ok_or_else(|| format!("`{what}` takes a list, got {v}"))
}

impl Cond {
    pub fn from_value(v: &Value) -> Result<Cond, String> {
        let (k, p) = one_key(v, "condition")?;
        Ok(match k.as_str() {
            "mode" => Cond::Mode(Mode::deserialize(&p).map_err(|e| format!("mode: {e}"))?),
            "not" => Cond::Not(Box::new(Cond::from_value(&p)?)),
            "any" => Cond::Any(
                list(&p, "any")?
                    .iter()
                    .map(Cond::from_value)
                    .collect::<Result<_, _>>()?,
            ),
            "all" => Cond::All(
                list(&p, "all")?
                    .iter()
                    .map(Cond::from_value)
                    .collect::<Result<_, _>>()?,
            ),
            "time" => match p.as_str() {
                Some(s) => {
                    let (from, to) = parse_window(s)?;
                    Cond::Time { from, to }
                }
                None => {
                    let get = |f: &str| {
                        p.get(f)
                            .and_then(Value::as_str)
                            .ok_or_else(|| format!("time: needs `{f}` = \"HH:MM\""))
                            .and_then(Endpoint::parse)
                            .map_err(|e| format!("time: {e}"))
                    };
                    Cond::Time {
                        from: get("from")?,
                        to: get("to")?,
                    }
                }
            },
            "days" => Cond::Days(
                list(&p, "days")?
                    .iter()
                    .map(|d| {
                        Weekday::deserialize(d)
                            .map_err(|_| format!("days: unknown day {d} (mon … sun)"))
                    })
                    .collect::<Result<_, _>>()?,
            ),
            _ => Cond::Feature { kind: k, params: p },
        })
    }

    pub fn to_value(&self) -> Value {
        match self {
            Cond::Mode(m) => serde_json::json!({ "mode": m.name() }),
            Cond::Not(c) => serde_json::json!({ "not": c.to_value() }),
            Cond::Any(c) => {
                serde_json::json!({ "any": c.iter().map(Cond::to_value).collect::<Vec<_>>() })
            }
            Cond::All(c) => {
                serde_json::json!({ "all": c.iter().map(Cond::to_value).collect::<Vec<_>>() })
            }
            Cond::Time { from, to } => {
                serde_json::json!({ "time": format!("{from}-{to}") })
            }
            Cond::Days(d) => serde_json::json!({ "days": d }),
            Cond::Feature { kind, params } => kind_value(kind, params),
        }
    }

    /// Every condition in the tree, this one first.
    pub fn walk<'a>(&'a self, out: &mut Vec<&'a Cond>) {
        out.push(self);
        match self {
            Cond::Not(c) => c.walk(out),
            Cond::Any(cs) | Cond::All(cs) => cs.iter().for_each(|c| c.walk(out)),
            _ => {}
        }
    }
}

impl<'de> Deserialize<'de> for Cond {
    fn deserialize<D: serde::Deserializer<'de>>(d: D) -> Result<Self, D::Error> {
        Cond::from_value(&Value::deserialize(d)?).map_err(serde::de::Error::custom)
    }
}

impl Serialize for Cond {
    fn serialize<S: serde::Serializer>(&self, s: S) -> Result<S::Ok, S::Error> {
        self.to_value().serialize(s)
    }
}

impl schemars::JsonSchema for Cond {
    fn schema_name() -> std::borrow::Cow<'static, str> {
        "Cond".into()
    }

    fn json_schema(_: &mut schemars::SchemaGenerator) -> schemars::Schema {
        schemars::json_schema!({
            "description": "A condition: a kind name (`\"game.active\"`) or a table with one key: `mode`, `not`, `any`, `all`, `time` (\"06:00-11:00\", \"11:00-sunset\", \"sunset-30m-06:00\", or { from, to }; sun times need [reactions] location), `days` ([\"mon\" …]) or a feature's kind with its params. `spectra rules list --kinds` lists the kinds.",
            "type": ["string", "object"]
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn parses_every_shape() {
        let c = Cond::from_value(&json!({"all": [
            "game.active",
            {"not": {"mode": "meeting"}},
            {"time": {"from": "08:00", "to": "19:30"}},
            {"days": ["mon", "fri"]},
            {"focus.class": ["zoom"]}
        ]}))
        .unwrap();
        let Cond::All(cs) = &c else { panic!() };
        assert_eq!(
            cs[0],
            Cond::Feature {
                kind: "game.active".into(),
                params: Value::Null
            }
        );
        assert_eq!(
            cs[1],
            Cond::Not(Box::new(Cond::Mode(Mode::User("meeting".into()))))
        );
        assert_eq!(
            cs[2],
            Cond::Time {
                from: Endpoint::At(Clock(480)),
                to: Endpoint::At(Clock(1170))
            }
        );
        assert_eq!(
            Cond::from_value(&json!({"time": "sunset-30m-06:00"})).unwrap(),
            Cond::Time {
                from: Endpoint::Sun {
                    set: true,
                    offset: -30
                },
                to: Endpoint::At(Clock(360))
            }
        );
        assert_eq!(cs[3], Cond::Days(vec![Weekday::Mon, Weekday::Fri]));
        assert_eq!(Cond::from_value(&c.to_value()).unwrap(), c, "round trip");
    }

    #[test]
    fn rejects_bad_shapes() {
        for v in [
            json!({"a": 1, "b": 2}),
            json!(3),
            json!({"time": {"from": "25:00", "to": "01:00"}}),
            json!({"time": "08:00"}),
            json!({"time": {"from": "dusk", "to": "01:00"}}),
            json!({"days": ["someday"]}),
            json!({"mode": "Bad"}),
            json!({"any": "x"}),
        ] {
            assert!(Cond::from_value(&v).is_err(), "{v}");
        }
    }
}

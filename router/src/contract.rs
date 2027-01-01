//! Contracts as the router sees them: `name@major`, a kind and the JSON
//! Schemas of the state, the commands and the events. The typed side
//! (`Contract`) lives in `contracts/`; the router only needs `Spec`.

use std::collections::BTreeSet;
use std::fmt;
use std::time::Duration;

use serde::de::DeserializeOwned;
use serde::{Deserialize, Serialize};
use serde_json::Value;

/// `network@1`: a breaking change is a new major, so the major is part of
/// the name and two majors are two contracts.
#[derive(Clone, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(try_from = "String", into = "String")]
pub struct ContractId {
    name: String,
    major: u32,
}

impl ContractId {
    pub fn parse(s: &str) -> anyhow::Result<ContractId> {
        let (name, major) = s
            .split_once('@')
            .ok_or_else(|| anyhow::anyhow!("contract {s:?}: expected name@major"))?;
        let ok = !name.is_empty()
            && name
                .chars()
                .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-');
        anyhow::ensure!(
            ok,
            "contract {s:?}: the name is lowercase letters, digits, -"
        );
        let major = major
            .parse()
            .map_err(|_| anyhow::anyhow!("contract {s:?}: the major is a number"))?;
        Ok(ContractId {
            name: name.into(),
            major,
        })
    }

    pub fn name(&self) -> &str {
        &self.name
    }

    pub fn major(&self) -> u32 {
        self.major
    }
}

impl TryFrom<String> for ContractId {
    type Error = anyhow::Error;
    fn try_from(s: String) -> anyhow::Result<Self> {
        ContractId::parse(&s)
    }
}

impl From<ContractId> for String {
    fn from(c: ContractId) -> String {
        c.to_string()
    }
}

impl fmt::Display for ContractId {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{}@{}", self.name, self.major)
    }
}

/// How many providers a contract has.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum Kind {
    /// One provider, picked by `[router] providers` (or the only one).
    Single,
    /// Every provider; the state is `{<node>: <its state>}`.
    Many,
}

/// What the router checks and routes by.
#[derive(Clone, Debug)]
pub struct Spec {
    pub id: ContractId,
    pub kind: Kind,
    /// Each subscribing node sees only its own key of the state (config@1).
    pub scoped: bool,
    pub state: Value,
    /// The commands as one schema of `{name, args}` objects.
    pub command: Value,
    /// The events as one schema of `{name, data}` objects.
    pub event: Value,
    pub commands: BTreeSet<String>,
    pub events: BTreeSet<String>,
    /// A command's result comes within this, or the caller gets a timeout.
    pub timeout: Duration,
}

/// The default command timeout: long enough for NetworkManager to accept a
/// connection (its outcome comes later, as state or an event).
pub const TIMEOUT: Duration = Duration::from_secs(10);

/// A contract in Rust: its types make the schemas, the QML and the docs.
/// `Command` is `#[serde(tag = "name", content = "args")]`, `Event`
/// `#[serde(tag = "name", content = "data")]`, both snake_case.
pub trait Contract {
    const ID: &'static str;
    const KIND: Kind;
    /// What the contract is for, for the docs.
    const ABOUT: &'static str;
    type State: Serialize + DeserializeOwned + schemars::JsonSchema + Default;
    type Command: Serialize + DeserializeOwned + schemars::JsonSchema;
    type Event: Serialize + DeserializeOwned + schemars::JsonSchema;

    fn spec() -> Spec {
        let command = schema_of::<Self::Command>();
        let event = schema_of::<Self::Event>();
        Spec {
            id: ContractId::parse(Self::ID).expect("a valid contract id"),
            kind: Self::KIND,
            scoped: false,
            state: schema_of::<Self::State>(),
            commands: tags(&command, "name"),
            events: tags(&event, "name"),
            command,
            event,
            timeout: TIMEOUT,
        }
    }
}

/// No commands or no events.
#[derive(Clone, Debug, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args")]
pub enum Never {}

pub fn schema_of<T: schemars::JsonSchema>() -> Value {
    serde_json::to_value(schemars::schema_for!(T)).expect("a schema serializes")
}

/// The schema a `$ref` (`#/$defs/Name`) points to inside `root`.
pub fn deref<'a>(root: &'a Value, r: &str) -> Option<&'a Value> {
    r.strip_prefix("#/")?
        .split('/')
        .try_fold(root, |v, k| v.get(k))
}

/// `s`, or what its `$ref` points to (`s` itself if that is unknown).
pub fn resolve<'a>(root: &'a Value, s: &'a Value) -> &'a Value {
    s.get("$ref")
        .and_then(Value::as_str)
        .and_then(|r| deref(root, r))
        .unwrap_or(s)
}

/// The variants of a tagged enum's schema: their `tag` constants.
pub fn tags(schema: &Value, tag: &str) -> BTreeSet<String> {
    variants(schema)
        .iter()
        .filter_map(|v| tag_of(v, tag))
        .collect()
}

/// A tagged enum's variant schemas (`oneOf`), or none.
pub fn variants(schema: &Value) -> Vec<&Value> {
    schema
        .get("oneOf")
        .or_else(|| schema.get("anyOf"))
        .and_then(Value::as_array)
        .map(|a| a.iter().collect())
        .unwrap_or_default()
}

/// The constant of a variant's `tag` property.
pub fn tag_of(variant: &Value, tag: &str) -> Option<String> {
    let p = variant.get("properties")?.get(tag)?;
    p.get("const")
        .or_else(|| p.get("enum").and_then(|e| e.get(0)))
        .and_then(Value::as_str)
        .map(String::from)
}

/// `config@1`: the router's own contract, each node's section of config.toml.
pub fn config_spec() -> Spec {
    Spec {
        id: ContractId::parse("config@1").expect("valid"),
        kind: Kind::Single,
        scoped: true,
        state: serde_json::json!({"type": "object"}),
        command: schema_of::<Never>(),
        event: schema_of::<Never>(),
        commands: BTreeSet::new(),
        events: BTreeSet::new(),
        timeout: TIMEOUT,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ids_parse_and_print() {
        let c = ContractId::parse("network@1").unwrap();
        assert_eq!((c.name(), c.major()), ("network", 1));
        assert_eq!(c.to_string(), "network@1");
        assert!(ContractId::parse("network").is_err());
        assert!(ContractId::parse("Net@1").is_err());
        assert!(ContractId::parse("net@x").is_err());
        let j: ContractId = serde_json::from_str("\"radios@2\"").unwrap();
        assert_eq!(j.major(), 2);
    }

    #[derive(Serialize, Deserialize, schemars::JsonSchema)]
    #[serde(tag = "name", content = "args", rename_all = "snake_case")]
    enum Cmd {
        Scan { on: bool },
        Forget { name: String },
        Stop,
    }

    #[test]
    fn command_names_come_from_the_enum() {
        let s = schema_of::<Cmd>();
        let names: Vec<_> = tags(&s, "name").into_iter().collect();
        assert_eq!(names, ["forget", "scan", "stop"]);
        assert!(tags(&schema_of::<Never>(), "name").is_empty());
    }
}

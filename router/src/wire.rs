//! Protocol v2's messages: JSON lines on the daemon socket beside v1's
//! (docs/protocol.md, "v2"). None of their `type`s is a v1 type, so a
//! v1 client never sees one unless it sends one.

use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::contract::ContractId;
use crate::graph::Graph;
use crate::manifest::Process;

/// A command's answer.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Outcome {
    pub ok: bool,
    #[serde(default, skip_serializing_if = "Value::is_null")]
    pub value: Value,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
}

impl Outcome {
    pub fn ok() -> Outcome {
        Outcome {
            ok: true,
            ..Outcome::default()
        }
    }

    pub fn err(e: impl Into<String>) -> Outcome {
        Outcome {
            ok: false,
            value: Value::Null,
            error: Some(e.into()),
        }
    }
}

/// Client (or in-process node) to router.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum In {
    /// This connection speaks only v2 from now: no more v1 pushes.
    Router,
    /// This connection starts the nodes of `process` (the shell's qs).
    Host {
        process: Process,
    },
    Register {
        node: String,
    },
    Unregister {
        node: String,
    },
    /// `node`: the subscribing node (absent: an observer, e.g. `spectra graph watch`).
    Subscribe {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        node: Option<String>,
        contract: ContractId,
    },
    Unsubscribe {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        node: Option<String>,
        contract: ContractId,
    },
    /// A provider's state change (`patch.rs`); its first one is its whole state.
    Publish {
        node: String,
        contract: ContractId,
        patch: Value,
    },
    /// `id` is the sender's, unique on its connection; `to` names the
    /// provider of a `many` contract. `args_held`: the sender keeps the
    /// args, which reach the router only if the provider is elsewhere.
    Command {
        node: String,
        contract: ContractId,
        id: u64,
        name: String,
        #[serde(default)]
        args: Value,
        #[serde(default, skip_serializing_if = "std::ops::Not::not")]
        args_held: bool,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        to: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        timeout_ms: Option<u64>,
    },
    /// A provider answers the router's command `id`.
    Result {
        node: String,
        id: u64,
        #[serde(flatten)]
        outcome: Outcome,
    },
    Event {
        node: String,
        contract: ContractId,
        name: String,
        #[serde(default)]
        data: Value,
    },
    /// A node of this connection broke (a QML load error): its restart policy applies.
    Failed {
        node: String,
        error: String,
    },
    Graph,
}

/// Router to client.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum Out {
    Registered {
        node: String,
    },
    /// The whole visible state, after a subscribe or after `absent`.
    Snapshot {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        node: Option<String>,
        contract: ContractId,
        state: Value,
    },
    Patch {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        node: Option<String>,
        contract: ContractId,
        patch: Value,
    },
    /// No provider (missing, not started, failed): degrade until a snapshot comes.
    Absent {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        node: Option<String>,
        contract: ContractId,
        reason: String,
    },
    /// To a provider: run `name` and answer with `result` of this `id`.
    Command {
        node: String,
        contract: ContractId,
        id: u64,
        name: String,
        args: Value,
        from: String,
        /// Sender and provider share this connection: `args` is null, they
        /// are the ones the sender kept for its command of this id.
        #[serde(default, skip_serializing_if = "Option::is_none")]
        args_of: Option<u64>,
    },
    /// To the sender of an `args_held` command whose provider is elsewhere:
    /// send it again with its args.
    SendArgs {
        id: u64,
    },
    /// To a contract's observers: a command was sent (never with its args).
    Called {
        contract: ContractId,
        name: String,
        from: String,
        to: String,
    },
    /// To the sender of a command: its `id`.
    Result {
        id: u64,
        #[serde(flatten)]
        outcome: Outcome,
    },
    Event {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        node: Option<String>,
        contract: ContractId,
        name: String,
        data: Value,
        from: String,
    },
    /// To a host: load this node (`path`: its QML file).
    Start {
        node: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        path: Option<std::path::PathBuf>,
    },
    Stop {
        node: String,
    },
    Graph {
        graph: Graph,
    },
    Error {
        message: String,
    },
}

/// The v2 message types, to tell a v2 line from a v1 one cheaply.
pub const IN_TYPES: &[&str] = &[
    "router",
    "host",
    "register",
    "unregister",
    "subscribe",
    "unsubscribe",
    "publish",
    "command",
    "result",
    "event",
    "failed",
    "graph",
];

/// True when `line`'s `type` is a v2 one.
pub fn is_v2(line: &str) -> bool {
    #[derive(Deserialize)]
    struct Kind<'a> {
        #[serde(rename = "type", borrow)]
        kind: std::borrow::Cow<'a, str>,
    }
    serde_json::from_str::<Kind>(line).is_ok_and(|k| IN_TYPES.contains(&k.kind.as_ref()))
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn lines_round_trip() {
        let l = r#"{"type":"command","node":"shell","contract":"network@1","id":3,"name":"connect","args":{"name":"home","psk":""}}"#;
        let m: In = serde_json::from_str(l).unwrap();
        assert!(matches!(&m, In::Command { id: 3, name, .. } if name == "connect"));
        assert_eq!(serde_json::to_string(&m).unwrap(), l);
        let r = Out::Result {
            id: 3,
            outcome: Outcome::err("timeout"),
        };
        assert_eq!(
            serde_json::to_value(&r).unwrap(),
            json!({"type":"result","id":3,"ok":false,"error":"timeout"})
        );
        let ok: In =
            serde_json::from_str(r#"{"type":"result","node":"n","id":1,"ok":true}"#).unwrap();
        assert_eq!(
            ok,
            In::Result {
                node: "n".into(),
                id: 1,
                outcome: Outcome::ok()
            }
        );
    }

    #[test]
    fn tells_v2_from_v1() {
        assert!(is_v2(r#"{"type":"subscribe","contract":"network@1"}"#));
        assert!(is_v2(r#"{"type":"graph"}"#));
        assert!(!is_v2(r#"{"type":"lock"}"#));
        assert!(!is_v2(
            r#"{"type":"radio_block","radio":"wifi","blocked":false}"#
        ));
        assert!(!is_v2("not json"));
    }

    #[test]
    fn no_v2_type_is_a_v1_type() {
        for t in IN_TYPES {
            let l = format!(r#"{{"type":"{t}"}}"#);
            let v1 = serde_json::from_str::<spectra_core::protocol::ClientMsg>(&l);
            let unknown = v1
                .as_ref()
                .err()
                .is_some_and(|e| e.to_string().contains("unknown variant"));
            assert!(unknown, "{t} is also a v1 type: {v1:?}");
        }
    }
}

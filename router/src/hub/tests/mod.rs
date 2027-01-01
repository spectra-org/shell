//! The router end to end through `Conn`s, with test contracts.

use std::time::Duration;

use serde::{Deserialize, Serialize};
use serde_json::{Value, json};

use super::*;
use crate::contract::{Contract, ContractId, Kind, Never};
use crate::manifest::{Manifest, Registry};

#[derive(Default, Serialize, Deserialize, schemars::JsonSchema)]
struct NetState {
    enabled: bool,
    current: Option<String>,
}

#[derive(Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
enum NetCmd {
    SetEnabled { on: bool },
    Scan,
}

#[derive(Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "data", rename_all = "snake_case")]
enum NetEvent {
    ConnectionFailed { name: String },
}

struct Net;
impl Contract for Net {
    const ID: &'static str = "network@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "test";
    type State = NetState;
    type Command = NetCmd;
    type Event = NetEvent;
}

struct Ind;
impl Contract for Ind {
    const ID: &'static str = "indicator@1";
    const KIND: Kind = Kind::Many;
    const ABOUT: &'static str = "test";
    type State = Value;
    type Command = Never;
    type Event = Never;
}

fn node(toml: &str) -> (String, Manifest) {
    let m = Manifest::parse(toml, std::path::Path::new("/nodes/x")).unwrap();
    (m.name.clone(), m)
}

fn registry(nodes: &[&str]) -> Registry {
    Registry {
        nodes: nodes.iter().map(|t| node(t)).collect(),
        errors: vec![],
    }
}

const WIFI: &str =
    "name = \"wifi\"\nprovides = [\"network@1\"]\nneeds = [\"config@1\"]\nprocess = \"qs\"";
const BAR: &str =
    "name = \"bar\"\nneeds = [\"network@1\", \"config@1\"]\nprocess = \"qs\"\nalways = true";

fn start(nodes: &[&str], factories: BTreeMap<String, Factory>, config: Value) -> Router {
    let (r, hub) = Router::start(Setup {
        specs: vec![Net::spec(), Ind::spec()],
        registry: registry(nodes),
        factories,
        config,
    });
    spectra_core::rt::spawn(hub);
    r
}

async fn recv(c: &Conn) -> Out {
    spectra_core::rt::time::timeout(Duration::from_secs(2), c.next())
        .await
        .expect("a message in time")
        .expect("router alive")
}

fn net() -> ContractId {
    ContractId::parse("network@1").unwrap()
}

async fn joined(r: &Router, node: &str) -> Conn {
    let c = r.connect();
    c.send(In::Register { node: node.into() });
    assert_eq!(recv(&c).await, Out::Registered { node: node.into() });
    c
}

fn publish(c: &Conn, node: &str, patch: Value) {
    c.send(In::Publish {
        node: node.into(),
        contract: net(),
        patch,
    });
}

fn subscribe(c: &Conn, node: Option<&str>, contract: &str) {
    c.send(In::Subscribe {
        node: node.map(String::from),
        contract: ContractId::parse(contract).unwrap(),
    });
}

mod commands;
mod deliver;
mod life;

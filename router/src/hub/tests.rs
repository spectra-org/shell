//! The router end to end through `Conn`s, with test contracts.

use std::sync::Arc;
use std::sync::atomic::{AtomicU32, Ordering};
use std::time::Duration;

use serde::{Deserialize, Serialize};
use serde_json::{Value, json};

use super::*;
use crate::contract::{Contract, ContractId, Kind, Never};
use crate::manifest::{Manifest, Registry};
use crate::wire::Outcome;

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

#[spectra_core::rt::test]
async fn snapshot_then_patches_and_absent_when_the_provider_goes() {
    let r = start(&[WIFI, BAR], BTreeMap::new(), json!({}));
    let bar = joined(&r, "bar").await;
    subscribe(&bar, Some("bar"), "network@1");
    assert!(matches!(recv(&bar).await, Out::Absent { reason, .. } if reason.contains("wifi")));
    let wifi = joined(&r, "wifi").await;
    publish(&wifi, "wifi", json!({"enabled": true, "current": null}));
    let snap = json!({"enabled": true, "current": null});
    assert_eq!(
        recv(&bar).await,
        Out::Snapshot {
            node: Some("bar".into()),
            contract: net(),
            state: snap
        }
    );
    publish(&wifi, "wifi", json!({"enabled": true, "current": "home"}));
    assert_eq!(
        recv(&bar).await,
        Out::Patch {
            node: Some("bar".into()),
            contract: net(),
            patch: json!({"current": "home"})
        }
    );
    // An observer gets the snapshot at once.
    let obs = r.connect();
    subscribe(&obs, None, "network@1");
    assert!(matches!(recv(&obs).await, Out::Snapshot { state, .. } if state["current"] == "home"));
    drop(wifi);
    assert!(matches!(recv(&bar).await, Out::Absent { .. }));
}

#[spectra_core::rt::test]
async fn commands_go_only_to_needs_and_get_one_result() {
    let r = start(&[WIFI, BAR], BTreeMap::new(), json!({}));
    let wifi = joined(&r, "wifi").await;
    publish(&wifi, "wifi", json!({"enabled": false, "current": null}));
    let bar = joined(&r, "bar").await;
    let cmd = |id, name: &str, args: Value| In::Command {
        node: "bar".into(),
        contract: net(),
        id,
        name: name.into(),
        args,
        args_held: false,
        to: None,
        timeout_ms: Some(100),
    };
    bar.send(cmd(1, "set_enabled", json!({"on": true})));
    let Out::Command { id, name, from, .. } = recv(&wifi).await else {
        panic!("a command")
    };
    assert_eq!((name.as_str(), from.as_str()), ("set_enabled", "bar"));
    wifi.send(In::Result {
        node: "wifi".into(),
        id,
        outcome: Outcome::ok(),
    });
    assert_eq!(
        recv(&bar).await,
        Out::Result {
            id: 1,
            outcome: Outcome::ok()
        }
    );
    // Unknown command, bad args, timeout.
    bar.send(cmd(2, "fly", Value::Null));
    assert!(
        matches!(recv(&bar).await, Out::Result { id: 2, outcome } if outcome.error.as_deref().unwrap_or("").contains("no command"))
    );
    bar.send(cmd(3, "set_enabled", json!({"on": "yes"})));
    assert!(matches!(recv(&bar).await, Out::Result { id: 3, outcome } if !outcome.ok));
    bar.send(cmd(4, "scan", Value::Null));
    assert!(matches!(recv(&wifi).await, Out::Command { .. }));
    assert!(
        matches!(recv(&bar).await, Out::Result { id: 4, outcome } if outcome.error.as_deref().unwrap_or("").contains("within 100 ms"))
    );
    // Not in its needs.
    wifi.send(In::Command {
        node: "wifi".into(),
        contract: net(),
        id: 5,
        name: "scan".into(),
        args: Value::Null,
        args_held: false,
        to: None,
        timeout_ms: None,
    });
    assert!(
        matches!(recv(&wifi).await, Out::Result { id: 5, outcome } if outcome.error.as_deref().unwrap_or("").contains("not in wifi's needs"))
    );
    // The provider leaves with a command open.
    bar.send(cmd(6, "scan", Value::Null));
    assert!(matches!(recv(&wifi).await, Out::Command { .. }));
    drop(wifi);
    assert!(
        matches!(recv(&bar).await, Out::Result { id: 6, outcome } if outcome.error.as_deref().unwrap_or("").contains("stopped"))
    );
}

#[spectra_core::rt::test]
async fn events_reach_subscribers_and_bad_state_is_refused() {
    let r = start(&[WIFI, BAR], BTreeMap::new(), json!({}));
    let wifi = joined(&r, "wifi").await;
    let bar = joined(&r, "bar").await;
    subscribe(&bar, Some("bar"), "network@1");
    assert!(matches!(recv(&bar).await, Out::Absent { .. }));
    publish(&wifi, "wifi", json!({"enabled": 3}));
    assert!(matches!(recv(&wifi).await, Out::Error { message } if message.contains("rejected")));
    wifi.send(In::Event {
        node: "wifi".into(),
        contract: net(),
        name: "connection_failed".into(),
        data: json!({"name": "home"}),
    });
    assert!(
        matches!(recv(&bar).await, Out::Event { name, from, .. } if name == "connection_failed" && from == "wifi")
    );
}

#[spectra_core::rt::test]
async fn many_collects_by_node_and_config_is_scoped() {
    let a = "name = \"a\"\nprovides = [\"indicator@1\"]\nprocess = \"qs\"";
    let b = "name = \"b\"\nprovides = [\"indicator@1\"]\nprocess = \"qs\"";
    let bar =
        "name = \"bar\"\nneeds = [\"indicator@1\", \"config@1\"]\nprocess = \"qs\"\nalways = true";
    let r = start(
        &[a, b, bar, WIFI],
        BTreeMap::new(),
        json!({"bar": {"size": 3}, "wifi": {"x": 1}}),
    );
    let bar = joined(&r, "bar").await;
    subscribe(&bar, Some("bar"), "config@1");
    assert!(matches!(recv(&bar).await, Out::Snapshot { state, .. } if state == json!({"size": 3})));
    let ind = ContractId::parse("indicator@1").unwrap();
    let (ca, cb) = (joined(&r, "a").await, joined(&r, "b").await);
    subscribe(&bar, None, "indicator@1");
    assert!(matches!(recv(&bar).await, Out::Absent { .. }));
    ca.send(In::Publish {
        node: "a".into(),
        contract: ind.clone(),
        patch: json!({"icon": "x"}),
    });
    assert!(
        matches!(recv(&bar).await, Out::Snapshot { state, .. } if state == json!({"a": {"icon": "x"}}))
    );
    cb.send(In::Publish {
        node: "b".into(),
        contract: ind.clone(),
        patch: json!({"icon": "y"}),
    });
    assert!(
        matches!(recv(&bar).await, Out::Patch { patch, .. } if patch == json!({"b": {"icon": "y"}}))
    );
    drop(ca);
    assert!(matches!(recv(&bar).await, Out::Patch { patch, .. } if patch == json!({"a": null})));
    r.reload(json!({"bar": {"size": 4}}));
    let m = recv(&bar).await;
    assert!(
        matches!(&m, Out::Snapshot { state, .. } if *state == json!({"size": 4})),
        "{m:?}"
    );
}

#[spectra_core::rt::test]
async fn config_shows_the_section_node_toml_names() {
    let audio = "name = \"audio\"\nneeds = [\"config@1\"]\nconfig = \"bar.audio\"\nprocess = \"qs\"\nalways = true";
    let r = start(
        &[audio],
        BTreeMap::new(),
        json!({"bar": {"audio": {"step": 0.1}}, "audio": {"no": 1}}),
    );
    let c = joined(&r, "audio").await;
    subscribe(&c, Some("audio"), "config@1");
    let m = recv(&c).await;
    assert!(
        matches!(&m, Out::Snapshot { state, .. } if *state == json!({"step": 0.1})),
        "{m:?}"
    );
}

fn counting(starts: Arc<AtomicU32>, fail: bool) -> Factory {
    Arc::new(move |h: NodeHandle| {
        starts.fetch_add(1, Ordering::SeqCst);
        Box::pin(async move {
            h.publish("network@1", json!({"enabled": true, "current": null}));
            if fail {
                anyhow::bail!("boom");
            }
            while h.next().await.is_some() {}
            Ok(())
        })
    })
}

const DWIFI: &str = "name = \"wifi\"\nprovides = [\"network@1\"]\nprocess = \"daemon\"";

#[spectra_core::rt::test]
async fn need_driven_start_and_restart_policies() {
    let starts = Arc::new(AtomicU32::new(0));
    let f = BTreeMap::from([("wifi".to_string(), counting(starts.clone(), false))]);
    // Nobody needs it: not started.
    let r = start(&[DWIFI], f.clone(), json!({}));
    let obs = r.connect();
    obs.send(In::Graph);
    let Out::Graph { graph } = recv(&obs).await else {
        panic!()
    };
    assert_eq!(graph.nodes[0].status, "stopped");
    assert_eq!(starts.load(Ordering::SeqCst), 0);
    // `always` bar needs it: started, its state reaches the bar.
    let r = start(&[DWIFI, BAR], f, json!({}));
    let bar = joined(&r, "bar").await;
    subscribe(&bar, Some("bar"), "network@1");
    assert!(matches!(recv(&bar).await, Out::Snapshot { .. }));
    assert_eq!(starts.load(Ordering::SeqCst), 1);

    // never: failed until a reload; once: one more start.
    for (policy, want) in [("never", 1), ("once", 2)] {
        let starts = Arc::new(AtomicU32::new(0));
        let f = BTreeMap::from([("wifi".to_string(), counting(starts.clone(), true))]);
        let w = format!("{DWIFI}\nrestart = \"{policy}\"");
        let r = start(&[&w, BAR], f, json!({}));
        let obs = r.connect();
        spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
        obs.send(In::Graph);
        let Out::Graph { graph } = recv(&obs).await else {
            panic!()
        };
        let wifi = graph.nodes.iter().find(|n| n.name == "wifi").unwrap();
        assert_eq!(
            (wifi.status.as_str(), wifi.error.as_deref()),
            ("failed", Some("boom")),
            "{policy}"
        );
        assert_eq!(starts.load(Ordering::SeqCst), want, "{policy}");
        assert!(
            graph
                .absent
                .iter()
                .any(|a| a.node == "bar" && a.reason.contains("failed"))
        );
        r.reload(json!({}));
        spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
        assert_eq!(
            starts.load(Ordering::SeqCst),
            want * 2,
            "{policy}: a reload starts it again"
        );
    }
}

#[spectra_core::rt::test]
async fn a_qs_host_is_told_what_to_start_and_stop() {
    let other = "name = \"iwd\"\nprovides = [\"network@1\"]\nprocess = \"qs\"";
    let r = start(
        &[WIFI, other, BAR],
        BTreeMap::new(),
        json!({"router": {"providers": {"network@1": "wifi"}}}),
    );
    let host = r.connect();
    host.send(In::Host {
        process: crate::manifest::Process::Qs,
    });
    let mut got = [recv(&host).await, recv(&host).await];
    got.sort_by_key(|o| format!("{o:?}"));
    assert!(matches!(&got[0], Out::Start { node, .. } if node == "bar"));
    assert!(
        matches!(&got[1], Out::Start { node, path } if node == "wifi" && path.as_ref().unwrap().ends_with("Node.qml"))
    );
    host.send(In::Register {
        node: "wifi".into(),
    });
    assert!(matches!(recv(&host).await, Out::Registered { .. }));
    // Another provider picked: wifi stops, iwd starts.
    r.reload(json!({"router": {"providers": {"network@1": "iwd"}}}));
    let mut got = [recv(&host).await, recv(&host).await];
    got.sort_by_key(|o| format!("{o:?}"));
    assert_eq!(
        got[0],
        Out::Start {
            node: "iwd".into(),
            path: Some("/nodes/x/Node.qml".into())
        }
    );
    assert_eq!(
        got[1],
        Out::Stop {
            node: "wifi".into()
        }
    );
}

/// Held args: a provider on the sender's own connection gets the command
/// without them (the router never sees them); elsewhere the router asks.
#[spectra_core::rt::test]
async fn held_args_stay_with_a_provider_on_the_same_connection() {
    let r = start(&[WIFI, BAR], BTreeMap::new(), json!({}));
    let held = |id, args: Value, args_held| In::Command {
        node: "bar".into(),
        contract: net(),
        id,
        name: "set_enabled".into(),
        args,
        args_held,
        to: None,
        timeout_ms: None,
    };
    let obs = r.connect();
    subscribe(&obs, None, "network@1");
    assert!(matches!(recv(&obs).await, Out::Absent { .. }));
    {
        // One connection for both, as the shell's qs.
        let qs = joined(&r, "wifi").await;
        qs.send(In::Register { node: "bar".into() });
        assert!(matches!(recv(&qs).await, Out::Registered { .. }));
        publish(&qs, "wifi", json!({"enabled": false, "current": null}));
        assert!(matches!(recv(&obs).await, Out::Snapshot { .. }));
        qs.send(held(7, Value::Null, true));
        let Out::Command { args, args_of, .. } = recv(&qs).await else {
            panic!("a command")
        };
        assert_eq!((args, args_of), (Value::Null, Some(7)));
        assert_eq!(
            recv(&obs).await,
            Out::Called {
                contract: net(),
                name: "set_enabled".into(),
                from: "bar".into(),
                to: "wifi".into(),
            }
        );
    }
    // Apart: asked for, then delivered as usual.
    let wifi = joined(&r, "wifi").await;
    publish(&wifi, "wifi", json!({"enabled": false, "current": null}));
    let bar = joined(&r, "bar").await;
    bar.send(held(8, Value::Null, true));
    assert_eq!(recv(&bar).await, Out::SendArgs { id: 8 });
    bar.send(held(8, json!({"on": true}), false));
    let Out::Command { args, args_of, .. } = recv(&wifi).await else {
        panic!("a command")
    };
    assert_eq!((args, args_of), (json!({"on": true}), None));
}

#[spectra_core::rt::test]
async fn views_list_every_nodes_views() {
    let clock = "name = \"clock\"\nprocess = \"none\"\n[[views]]\nid = \"clock\"\nfile = \"Clock.qml\"\nfits = [\"bar\"]";
    let shell = "name = \"shell\"\nneeds = [\"views@1\"]\nprocess = \"qs\"\nalways = true";
    let r = start(&[clock, shell], BTreeMap::new(), json!({}));
    let c = joined(&r, "shell").await;
    subscribe(&c, Some("shell"), "views@1");
    let m = recv(&c).await;
    let Out::Snapshot { state, .. } = &m else {
        panic!("{m:?}")
    };
    assert_eq!(state["views"]["clock"]["node"], "clock");
    assert_eq!(state["views"]["clock"]["file"], "Clock.qml");
    assert_eq!(state["views"]["clock"]["dir"], "/nodes/x");
}

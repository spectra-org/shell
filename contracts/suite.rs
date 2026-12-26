//! The suite every provider of a contract passes, run through a real
//! router: its first state is valid, every command gets one result in
//! time, every event fits the schema, and the state stays valid.

use std::collections::BTreeMap;
use std::time::Duration;

use serde_json::{Map, Value, json};
use spectra_router::{
    Factory, In, Kind, Manifest, Out, Registry, Router, Setup, check, contract, patch,
};

use crate::Entry;

/// How long a provider may take for its first state and each answer.
pub const WAIT: Duration = Duration::from_secs(2);

/// Runs the suite against the daemon node `factory` provides.
pub async fn check(entry: &Entry, factory: Factory) -> Result<(), String> {
    let id = entry.spec.id.to_string();
    let manifest = |toml: String| Manifest::parse(&toml, std::path::Path::new("/suite")).unwrap();
    let provider = manifest(format!(
        "name = \"provider\"\nprovides = [\"{id}\"]\nprocess = \"daemon\""
    ));
    let consumer = manifest(format!(
        "name = \"suite\"\nneeds = [\"{id}\"]\nprocess = \"qs\"\nalways = true"
    ));
    let (router, hub) = Router::start(Setup {
        specs: crate::specs(),
        registry: Registry {
            nodes: BTreeMap::from([("provider".into(), provider), ("suite".into(), consumer)]),
            errors: vec![],
        },
        factories: BTreeMap::from([("provider".into(), factory)]),
        config: json!({}),
    });
    let hub = spectra_core::rt::spawn(hub);
    let r = run(&router, entry).await;
    hub.abort();
    r
}

async fn run(router: &Router, entry: &Entry) -> Result<(), String> {
    let spec = &entry.spec;
    let c = router.connect();
    c.send(In::Register {
        node: "suite".into(),
    });
    c.send(In::Subscribe {
        node: Some("suite".into()),
        contract: spec.id.clone(),
    });
    // A `many` contract shows `{<node>: <state>}`: the suite looks at its provider.
    let many = spec.kind == Kind::Many;
    let mut state = loop {
        match next(&c).await? {
            Out::Snapshot { state, .. } if many && state.get("provider").is_none() => {}
            Out::Snapshot { state, .. } => break state,
            Out::Absent { reason, .. } if reason.contains("failed") => {
                return Err(format!("{}: provider failed: {reason}", spec.id));
            }
            _ => {}
        }
    };
    let own = |s: &Value| {
        if many {
            s["provider"].clone()
        } else {
            s.clone()
        }
    };
    valid(&spec.state, &own(&state), "first state")?;
    for (i, name) in spec.commands.iter().enumerate() {
        let args = sample_args(&spec.command, name);
        c.send(In::Command {
            args_held: false,
            node: "suite".into(),
            contract: spec.id.clone(),
            id: i as u64,
            name: name.clone(),
            args,
            to: many.then(|| "provider".to_string()),
            timeout_ms: Some(WAIT.as_millis() as u64 / 2),
        });
        loop {
            match next(&c).await? {
                Out::Result { id, outcome } if id == i as u64 => {
                    let timed_out = outcome
                        .error
                        .as_deref()
                        .is_some_and(|e| e.contains("within"));
                    if timed_out {
                        return Err(format!("{} {name}: no result", spec.id));
                    }
                    break;
                }
                Out::Patch { patch: p, .. } => patch::merge(&mut state, &p),
                Out::Event { name: e, data, .. } => {
                    let msg = if data.is_null() {
                        json!({"name": e})
                    } else {
                        json!({"name": e, "data": data})
                    };
                    valid(&spec.event, &msg, &format!("event {e}"))?;
                }
                _ => {}
            }
        }
    }
    valid(&spec.state, &own(&state), "state after the commands")
}

async fn next(c: &spectra_router::Conn) -> Result<Out, String> {
    spectra_core::rt::time::timeout(WAIT, c.next())
        .await
        .map_err(|_| "the provider did not answer in time".to_string())?
        .ok_or_else(|| "the router stopped".to_string())
}

fn valid(schema: &Value, v: &Value, what: &str) -> Result<(), String> {
    check::validate(schema, v).map_err(|e| format!("{what}: {e}"))
}

/// Arguments that fit command `name` of a tagged enum schema.
pub fn sample_args(schema: &Value, name: &str) -> Value {
    contract::variants(schema)
        .into_iter()
        .find(|v| contract::tag_of(v, "name").as_deref() == Some(name))
        .and_then(|v| v.get("properties")?.get("args"))
        .map(|a| sample(schema, a))
        .unwrap_or(Value::Null)
}

/// The plainest value that fits `s` (`root` resolves `$ref`s).
pub fn sample(root: &Value, s: &Value) -> Value {
    if let Some(r) = s.get("$ref").and_then(Value::as_str) {
        let t = r
            .strip_prefix("#/")
            .and_then(|p| p.split('/').try_fold(root, |v, k| v.get(k)));
        return t.map_or(Value::Null, |t| sample(root, t));
    }
    if let Some(c) = s.get("const") {
        return c.clone();
    }
    if let Some(e) = s.get("enum").and_then(|e| e.get(0)) {
        return e.clone();
    }
    for k in ["oneOf", "anyOf"] {
        if let Some(first) = s.get(k).and_then(|v| v.get(0)) {
            return sample(root, first);
        }
    }
    let ty = match s.get("type") {
        Some(Value::Array(ts)) => ts.iter().filter_map(Value::as_str).find(|t| *t != "null"),
        Some(Value::String(t)) => Some(t.as_str()),
        _ => None,
    };
    match ty {
        Some("object") => {
            let props = s.get("properties").and_then(Value::as_object);
            let m: Map<String, Value> = props
                .into_iter()
                .flatten()
                .map(|(k, v)| (k.clone(), sample(root, v)))
                .collect();
            Value::Object(m)
        }
        Some("string") => json!("fake"),
        Some("boolean") => json!(false),
        Some("integer" | "number") => s.get("minimum").cloned().unwrap_or(json!(0)),
        Some("array") => json!([]),
        _ => Value::Null,
    }
}

//! The power@1 node against the fake port, through a real router. Nothing
//! here touches a bus: the power actions are only recorded.

use std::sync::{Arc, Mutex};
use std::time::Duration;

use serde_json::{Value, json};
use spectra_core::rt::sync::mpsc;
use spectra_router::{Factory, In, Manifest, Out, Registry, Router, Setup, patch};

use super::{Fake, discharging, profiles};
use crate::port::{Action, Device, DeviceKind, Update};

type Calls = (Arc<Mutex<Vec<String>>>, Arc<Mutex<Vec<Action>>>);

fn mouse() -> Device {
    Device {
        kind: DeviceKind::Mouse,
        name: "MX Master".into(),
        percent: 72.4,
        charge: spectra_core::model::Charge::Discharging,
        time_to_empty_s: 600,
        time_to_full_s: 0,
    }
}

fn fake(updates: Vec<Update>) -> (Factory, Calls) {
    let calls: Calls = Default::default();
    let c = calls.clone();
    let f: Factory = Arc::new(move |h| {
        let (feed, frx) = mpsc::unbounded_channel();
        for u in &updates {
            feed.send(u.clone()).unwrap();
        }
        // The feed stays open: a real watch never ends while UPower is there.
        std::mem::forget(feed);
        let fake = Fake {
            rx: Mutex::new(Some(frx)),
            sets: c.0.clone(),
            devices: vec![mouse()],
            acts: c.1.clone(),
        };
        Box::pin(crate::node::run(h, Arc::new(fake)))
    });
    (f, calls)
}

fn entry(id: &str) -> spectra_contracts::Entry {
    spectra_contracts::all()
        .into_iter()
        .find(|e| e.spec.id.to_string() == id)
        .unwrap()
}

#[spectra_core::rt::test]
async fn passes_the_power_and_indicator_suites() {
    let (f, (sets, acts)) = fake(vec![discharging(64.0), profiles("balanced")]);
    spectra_contracts::suite::check(&entry("power@1"), f)
        .await
        .unwrap();
    // The suite's sample profile is not one on offer; its action reaches the port only.
    assert!(sets.lock().unwrap().is_empty());
    assert_eq!(acts.lock().unwrap().len(), 1);
    let (f, _) = fake(vec![discharging(64.0)]);
    spectra_contracts::suite::check(&entry("indicator@1"), f)
        .await
        .unwrap();
}

#[spectra_core::rt::test]
async fn a_machine_without_anything_is_a_valid_state() {
    let (f, _) = fake(vec![Update::Battery(None), Update::Profiles(None)]);
    spectra_contracts::suite::check(&entry("power@1"), f)
        .await
        .unwrap();
}

/// A router with the node and a consumer; `state` follows the snapshots.
struct Run {
    conn: spectra_router::Conn,
    state: Value,
}

impl Run {
    async fn start(updates: Vec<Update>, config: Value) -> (Run, Calls, Router) {
        let (factory, calls) = fake(updates);
        let manifest = |t: &str| Manifest::parse(t, std::path::Path::new("/t")).unwrap();
        let (router, hub) = Router::start(Setup {
            specs: spectra_contracts::specs(),
            registry: Registry {
                nodes: [
                    (
                        "power".into(),
                        manifest(
                            "name = \"power\"\nprovides = [\"power@1\", \"indicator@1\"]\nneeds = [\"config@1\"]\nprocess = \"daemon\"",
                        ),
                    ),
                    (
                        "c".into(),
                        manifest("name = \"c\"\nneeds = [\"power@1\"]\nprocess = \"qs\"\nalways = true"),
                    ),
                ]
                .into(),
                errors: vec![],
            },
            factories: [("power".to_string(), factory)].into(),
            config,
        });
        spectra_core::rt::spawn(hub);
        let conn = router.connect();
        conn.send(In::Register { node: "c".into() });
        conn.send(In::Subscribe {
            node: Some("c".into()),
            contract: spectra_router::ContractId::parse("power@1").unwrap(),
        });
        let run = Run {
            conn,
            state: Value::Null,
        };
        (run, calls, router)
    }

    async fn next(&mut self) -> Option<Out> {
        let m = spectra_core::rt::time::timeout(Duration::from_millis(300), self.conn.next())
            .await
            .ok()??;
        match &m {
            Out::Snapshot { state, .. } => self.state = state.clone(),
            Out::Patch { patch: p, .. } => patch::merge(&mut self.state, p),
            _ => {}
        }
        Some(m)
    }

    async fn settle(&mut self) {
        while self.next().await.is_some() {}
    }

    async fn command(&mut self, id: u64, name: &str, args: Value) -> (bool, Option<String>) {
        self.conn.send(In::Command {
            args_held: false,
            node: "c".into(),
            contract: spectra_router::ContractId::parse("power@1").unwrap(),
            id,
            name: name.into(),
            args,
            to: None,
            timeout_ms: None,
        });
        loop {
            if let Out::Result {
                id: got, outcome, ..
            } = self.next().await.expect("a result")
                && got == id
            {
                return (outcome.ok, outcome.error);
            }
        }
    }
}

#[spectra_core::rt::test]
async fn batteries_profile_and_thresholds() {
    let (mut r, (sets, acts), _router) = Run::start(
        vec![discharging(10.0), profiles("balanced")],
        json!({"power": {"low": 30, "critical": 12}}),
    )
    .await;
    r.settle().await;
    assert_eq!(r.state["percent"], 10);
    assert_eq!(
        (&r.state["low"], &r.state["critical"]),
        (&json!(30), &json!(12))
    );
    assert_eq!(r.state["batteries"][0]["device"], "mouse");
    assert_eq!(r.state["batteries"][0]["percent"], 72);
    assert_eq!(r.state["batteries"][0]["timeLeftS"], 600);
    assert_eq!(
        r.command(1, "set_profile", json!({"profile": "performance"}))
            .await,
        (true, None)
    );
    assert_eq!(
        r.command(2, "set_profile", json!({"profile": "turbo"}))
            .await,
        (false, Some("no profile \"turbo\"".into()))
    );
    assert_eq!(*sets.lock().unwrap(), ["performance"]);
    assert_eq!(
        r.command(3, "act", json!({"action": "suspend"})).await,
        (true, None)
    );
    assert_eq!(*acts.lock().unwrap(), [Action::Suspend]);
}

#[spectra_core::rt::test]
async fn disabled_reads_nothing() {
    let (mut r, _, _router) = Run::start(
        vec![discharging(10.0), profiles("balanced")],
        json!({"power": {"enable": false}}),
    )
    .await;
    r.settle().await;
    assert_eq!(r.state["present"], false);
    assert_eq!(r.state["upower"], false);
    assert_eq!(r.state["profiles"], json!([]));
    assert_eq!(r.state["batteries"], json!([]));
}

//! The pairing@1 node against the fake port, through a real router.

use std::collections::BTreeMap;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use serde_json::{Value, json};
use spectra_core::rt::sync::mpsc::UnboundedSender;
use spectra_core::rt::sync::oneshot;
use spectra_router::{Conn, Factory, In, Manifest, Out, Registry, Router, Setup, patch};

use super::{Calls, Fake, PairEnd};
use crate::port::{Ask, Update};

const DEV: &str = "/org/bluez/hci0/dev_AA_BB";

/// Where the fake's pairing sends the agent's questions.
type Asks = Arc<Mutex<Option<UnboundedSender<Update>>>>;

struct T {
    _router: Router,
    c: Conn,
    calls: Arc<Mutex<Calls>>,
    pair_end: PairEnd,
    asks: Asks,
    state: Value,
    events: Vec<(String, Value)>,
    next_id: u64,
}

fn fake() -> (Factory, Arc<Mutex<Calls>>, PairEnd, Asks) {
    let calls = Arc::new(Mutex::new(Calls::default()));
    let pair_end: PairEnd = Arc::default();
    let asks: Asks = Arc::default();
    let (c, p, a) = (calls.clone(), pair_end.clone(), asks.clone());
    let f: Factory = Arc::new(move |h| {
        let fake = Fake {
            rx: Mutex::new(None),
            calls: c.clone(),
            pair_end: p.clone(),
            asks: a.clone(),
        };
        Box::pin(crate::pairing::node::run(h, Arc::new(fake)))
    });
    (f, calls, pair_end, asks)
}

fn pairing() -> spectra_contracts::Entry {
    spectra_contracts::all()
        .into_iter()
        .find(|e| e.spec.id.to_string() == "pairing@1")
        .unwrap()
}

async fn start() -> T {
    let (f, calls, pair_end, asks) = fake();
    let m = |toml: &str| Manifest::parse(toml, std::path::Path::new("/t")).unwrap();
    let (router, hub) = Router::start(Setup {
        specs: spectra_contracts::specs(),
        registry: Registry {
            nodes: BTreeMap::from([
                (
                    "pairing".into(),
                    m("name = \"pairing\"\nprovides = [\"pairing@1\"]\nprocess = \"daemon\""),
                ),
                (
                    "probe".into(),
                    m("name = \"probe\"\nneeds = [\"pairing@1\"]\nprocess = \"qs\"\nalways = true"),
                ),
            ]),
            errors: vec![],
        },
        factories: BTreeMap::from([("pairing".into(), f)]),
        config: json!({}),
    });
    spectra_core::rt::spawn(hub);
    let c = router.connect();
    c.send(In::Register {
        node: "probe".into(),
    });
    c.send(In::Subscribe {
        node: Some("probe".into()),
        contract: spectra_router::ContractId::parse("pairing@1").unwrap(),
    });
    let mut t = T {
        _router: router,
        c,
        calls,
        pair_end,
        asks,
        state: Value::Null,
        events: vec![],
        next_id: 0,
    };
    t.settle().await;
    t
}

impl T {
    /// Reads what comes until a quiet 100 ms.
    async fn settle(&mut self) {
        while let Ok(Some(o)) =
            spectra_core::rt::time::timeout(Duration::from_millis(100), self.c.next()).await
        {
            self.take(o);
        }
    }

    fn take(&mut self, o: Out) -> Option<(u64, spectra_router::Outcome)> {
        match o {
            Out::Snapshot { state, .. } => self.state = state,
            Out::Patch { patch: p, .. } => patch::merge(&mut self.state, &p),
            Out::Event { name, data, .. } => self.events.push((name, data)),
            Out::Result { id, outcome } => return Some((id, outcome)),
            _ => {}
        }
        None
    }

    async fn cmd(&mut self, name: &str, args: Value) -> spectra_router::Outcome {
        self.next_id += 1;
        let want = self.next_id;
        self.c.send(In::Command {
            args_held: false,
            node: "probe".into(),
            contract: spectra_router::ContractId::parse("pairing@1").unwrap(),
            id: want,
            name: name.into(),
            args,
            to: None,
            timeout_ms: Some(1000),
        });
        loop {
            let o = self.c.next().await.expect("the router runs");
            if let Some((id, outcome)) = self.take(o)
                && id == want
            {
                self.settle().await;
                return outcome;
            }
        }
    }

    fn ask(&self, a: Ask) {
        let tx = self.asks.lock().unwrap().clone().expect("a pairing runs");
        tx.send(Update::Ask(a)).unwrap();
    }

    fn end(&self) -> oneshot::Sender<Result<(), String>> {
        let (tx, rx) = oneshot::channel();
        *self.pair_end.lock().unwrap() = Some(rx);
        tx
    }
}

#[spectra_core::rt::test]
async fn passes_the_pairing_suite() {
    let (f, ..) = fake();
    spectra_contracts::suite::check(&pairing(), f)
        .await
        .unwrap();
}

#[spectra_core::rt::test]
async fn a_code_is_confirmed_then_the_pairing_ends() {
    let mut t = start().await;
    assert_eq!(t.state, json!({"pairing": null}));
    let end = t.end();
    assert!(t.cmd("pair", json!({"device": DEV})).await.ok);
    assert_eq!(t.state["pairing"]["step"], "working");
    t.ask(Ask::Confirm {
        device: DEV.into(),
        passkey: 482915,
    });
    t.settle().await;
    assert_eq!(t.state["pairing"]["step"], "confirm");
    assert_eq!(t.state["pairing"]["passkey"], 482915);
    assert_eq!(t.events[0].0, "asked");
    // A second pairing waits for this one.
    let other = t
        .cmd("pair", json!({"device": "/org/bluez/hci0/dev_CC"}))
        .await;
    assert_eq!(other.error.as_deref(), Some("a pairing runs already"));
    assert!(t.cmd("answer", json!({"accept": true, "pin": ""})).await.ok);
    assert_eq!(t.calls.lock().unwrap().answers, [Some(String::new())]);
    assert_eq!(t.calls.lock().unwrap().pairs, [DEV]);
    end.send(Ok(())).unwrap();
    t.settle().await;
    assert_eq!(t.state, json!({"pairing": null}));
    let ended = t.events.iter().find(|(n, _)| n == "ended").unwrap();
    assert_eq!(ended.1, json!({"device": DEV, "error": null}));
}

#[spectra_core::rt::test]
async fn a_pin_goes_to_the_agent() {
    let mut t = start().await;
    let _end = t.end();
    t.cmd("pair", json!({"device": DEV})).await;
    t.ask(Ask::Pin { device: DEV.into() });
    t.settle().await;
    assert_eq!(t.state["pairing"]["step"], "pin");
    t.cmd("answer", json!({"accept": true, "pin": "0000"}))
        .await;
    assert_eq!(t.calls.lock().unwrap().answers, [Some("0000".to_string())]);
    t.ask(Ask::Passkey { device: DEV.into() });
    t.settle().await;
    assert_eq!(t.state["pairing"]["step"], "passkey");
}

#[spectra_core::rt::test]
async fn declining_cancels_the_pairing() {
    let mut t = start().await;
    let _end = t.end();
    t.cmd("pair", json!({"device": DEV})).await;
    assert!(
        t.cmd("answer", json!({"accept": false, "pin": ""}))
            .await
            .ok
    );
    assert_eq!(t.state, json!({"pairing": null}));
    let c = t.calls.lock().unwrap();
    assert_eq!(
        (c.answers.as_slice(), c.cancels.as_slice()),
        (&[None][..], &[DEV.to_string()][..])
    );
}

#[spectra_core::rt::test]
async fn bad_requests_are_errors() {
    let mut t = start().await;
    let r = t.cmd("pair", json!({"device": "/not/bluez"})).await;
    assert!(r.error.unwrap().contains("not a BlueZ device"));
    let r = t.cmd("answer", json!({"accept": true, "pin": ""})).await;
    assert_eq!(r.error.as_deref(), Some("no pairing"));
}

#[spectra_core::rt::test(paused)]
async fn a_failure_shows_then_clears() {
    let mut t = start().await;
    let end = t.end();
    t.cmd("pair", json!({"device": DEV})).await;
    end.send(Err("org.bluez.Error.AuthenticationFailed".into()))
        .unwrap();
    t.settle().await;
    assert_eq!(t.state["pairing"]["step"], "failed");
    assert_eq!(t.state["pairing"]["error"], "AuthenticationFailed");
    let ended = t.events.iter().find(|(n, _)| n == "ended").unwrap();
    assert_eq!(ended.1["error"], "AuthenticationFailed");
    spectra_core::rt::time::advance(crate::pairing::node::FAILED_FOR + Duration::from_secs(1))
        .await;
    t.settle().await;
    assert_eq!(t.state, json!({"pairing": null}));
}

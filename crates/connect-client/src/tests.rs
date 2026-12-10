use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};

use serde_json::json;
use spectra_connect_core::model::{Battery, ConnectState, Device, Pairing};
use spectra_core::model::{ConnectInfo, ConnectOp};
use spectra_core::rt::net::UnixListener;
use spectra_core::rt::sync::broadcast::Receiver;

use super::*;

fn counter() -> (
    Arc<AtomicUsize>,
    Box<dyn Fn() -> std::io::Result<()> + Send + Sync>,
) {
    let n = Arc::new(AtomicUsize::new(0));
    let m = n.clone();
    (
        n,
        Box::new(move || {
            m.fetch_add(1, Ordering::Relaxed);
            Ok(())
        }),
    )
}

async fn until<T>(rx: &mut Receiver<Event>, f: impl Fn(&Event) -> Option<T>) -> T {
    spectra_core::rt::time::timeout(Duration::from_secs(5), async {
        loop {
            if let Ok(e) = rx.recv().await
                && let Some(t) = f(&e)
            {
                return t;
            }
        }
    })
    .await
    .expect("the awaited event")
}

fn phone(reachable: bool, charge: u8) -> ConnectState {
    ConnectState {
        available: true,
        devices: vec![Device {
            id: "p1".into(),
            name: "Pixel 8".into(),
            kind: "phone".into(),
            reachable,
            paired: true,
            pairing: Pairing::None,
            battery: Some(Battery {
                charge,
                charging: false,
            }),
            unread: 3,
            key: "4F2A91C7".into(),
            ..Default::default()
        }],
    }
}

fn state_line(s: ConnectState) -> String {
    let mut l = serde_json::to_string(&ServerMsg::State { state: s }).unwrap();
    l.push('\n');
    l
}

#[spectra_core::rt::test]
async fn mirrors_the_state_as_host_and_carries_out_commands() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("p.sock");
    let listener = UnixListener::bind(&sock).unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (spawns, spawn) = counter();
    let (opened, messages) = counter();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: sock.clone(),
            wanted: true,
            device: String::new(),
            spawn,
            messages,
            build: Build::default(),
        },
    ));
    let (s, _) = listener.accept().await.unwrap();
    let mut lines = BufReader::new(s.clone()).lines();
    let mut w = s;
    let hello: serde_json::Value =
        serde_json::from_str(&lines.next_line().await.unwrap().unwrap()).unwrap();
    assert_eq!(
        hello,
        json!({"type":"hello","client":"spectra","role":"host"})
    );
    w.write_all(state_line(phone(true, 72)).as_bytes())
        .await
        .unwrap();
    let i = until(&mut rx, |e| {
        e.part::<ConnectInfo>().filter(|i| i.available).cloned()
    })
    .await;
    assert!(i.enable && i.connected());
    assert_eq!(i.charge(), Some(72));
    assert_eq!(i.devices[0].pairing, "none");
    assert_eq!(
        (i.devices[0].unread, i.devices[0].key.as_str()),
        (3, "4F2A91C7")
    );

    // A command goes to the service with a seq; its error comes back as a notice.
    bus.publish(Event::Client(Shell::Connect {
        op: ConnectOp::Ring,
        device: String::new(),
        arg: String::new(),
    }));
    let ring: serde_json::Value =
        serde_json::from_str(&lines.next_line().await.unwrap().unwrap()).unwrap();
    assert_eq!(ring, json!({"type":"ring","seq":1,"device":""}));
    w.write_all(b"{\"type\":\"done\",\"seq\":1,\"error\":\"not reachable\"}\n")
        .await
        .unwrap();
    let body = until(&mut rx, |e| match e {
        Event::Notice { summary, body } if summary == "Find my phone" => Some(body.clone()),
        _ => None,
    })
    .await;
    assert_eq!(body, "not reachable");

    // Messages opens the app's window; nothing goes to the service.
    bus.publish(Event::Client(Shell::Connect {
        op: ConnectOp::Messages,
        device: String::new(),
        arg: String::new(),
    }));
    bus.publish(Event::Client(Shell::Connect {
        op: ConnectOp::Ping,
        device: "p1".into(),
        arg: String::new(),
    }));
    let ping: serde_json::Value =
        serde_json::from_str(&lines.next_line().await.unwrap().unwrap()).unwrap();
    assert_eq!(ping["type"], "ping");
    assert_eq!(ping["seq"], 3, "{ping}");
    assert_eq!(opened.load(Ordering::Relaxed), 1);

    // Out of reach: last seen is noted; the rules see the change.
    w.write_all(state_line(phone(false, 72)).as_bytes())
        .await
        .unwrap();
    let (before, now) = until(&mut rx, |e| match e {
        Event::ConnectChanged {
            before: Some(b),
            now,
        } if !now.connected() => Some((b.clone(), now.clone())),
        _ => None,
    })
    .await;
    assert!(before.connected());
    assert!(now.devices[0].last_seen_ms > 0);
    assert_eq!(now.charge(), None);
    assert_eq!(spawns.load(Ordering::Relaxed), 0, "a service answered");
}

#[spectra_core::rt::test]
async fn off_publishes_once_and_never_starts_the_service() {
    let d = tempfile::tempdir().unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (spawns, spawn) = counter();
    let (_, messages) = counter();
    run(
        bus.clone(),
        Opts {
            socket: d.path().join("none.sock"),
            wanted: false,
            device: "Pixel".into(),
            spawn,
            messages,
            build: Build::default(),
        },
    )
    .await
    .unwrap();
    let i = until(&mut rx, |e| e.part::<ConnectInfo>().cloned()).await;
    assert!(!i.enable && !i.available);
    assert_eq!(i.device, "Pixel");
    assert_eq!(spawns.load(Ordering::Relaxed), 0);
}

#[spectra_core::rt::test]
async fn starts_the_service_and_a_bye_holds_it() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("p.sock");
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (spawns, spawn) = counter();
    let (_, messages) = counter();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: sock.clone(),
            wanted: true,
            device: String::new(),
            spawn,
            messages,
            build: Build::default(),
        },
    ));
    // No service: started once (backing off), and a command says so.
    spectra_core::rt::time::sleep(Duration::from_millis(100)).await;
    assert_eq!(spawns.load(Ordering::Relaxed), 1);
    bus.publish(Event::Client(Shell::Connect {
        op: ConnectOp::Ping,
        device: String::new(),
        arg: String::new(),
    }));
    let body = until(&mut rx, |e| match e {
        Event::Notice { body, .. } => Some(body.clone()),
        _ => None,
    })
    .await;
    assert!(body.contains("not running"), "{body}");

    let listener = UnixListener::bind(&sock).unwrap();
    let (s, _) = listener.accept().await.unwrap();
    assert_eq!(
        spawns.load(Ordering::Relaxed),
        1,
        "connected before a second start"
    );
    // Read the hello first: closing with it unread resets the connection.
    let mut lines = BufReader::new(s.clone()).lines();
    lines.next_line().await.unwrap();
    let mut w = s;
    w.write_all(b"{\"type\":\"bye\"}\n").await.unwrap();
    drop((w, lines));
    drop(listener);
    std::fs::remove_file(&sock).unwrap();
    spectra_core::rt::time::sleep(Duration::from_millis(1500)).await;
    assert_eq!(
        spawns.load(Ordering::Relaxed),
        1,
        "quit on purpose: not again"
    );
}

mod kinds {
    use serde_json::{Value, json};
    use spectra_core::bus::Event;
    use spectra_core::model::{ConnectBattery, ConnectDevice, ConnectInfo};
    use spectra_core::reactions::Registry;

    fn info(reachable: bool, charge: Option<u8>) -> ConnectInfo {
        ConnectInfo {
            enable: true,
            available: true,
            device: String::new(),
            devices: vec![ConnectDevice {
                id: "p1".into(),
                name: "Pixel 8".into(),
                paired: true,
                reachable,
                battery: charge.map(|c| ConnectBattery {
                    charge: c,
                    charging: false,
                }),
                ..Default::default()
            }],
        }
    }

    fn change(b: ConnectInfo, n: ConnectInfo) -> Event {
        Event::ConnectChanged {
            before: Some(Box::new(b)),
            now: Box::new(n),
        }
    }

    fn trigger(r: &Registry, kind: &str, params: Value, e: &Event) -> Option<Value> {
        let (_, m) = r.triggers.iter().find(|(k, _)| k.kind == kind).unwrap();
        m(&params, e)
    }

    fn cond(r: &Registry, kind: &str, params: Value, e: &Event) -> Option<bool> {
        let (_, o) = r.conditions.iter().find(|(k, _)| k.kind == kind).unwrap();
        o(&params, e)
    }

    #[test]
    fn connected_fires_on_the_switch_only() {
        let r = crate::kinds::registry();
        let come = change(info(false, None), info(true, Some(50)));
        assert_eq!(
            trigger(&r, "connect.connected", json!(true), &come),
            Some(json!({"device": "Pixel 8", "charge": 50}))
        );
        assert_eq!(trigger(&r, "connect.connected", json!(false), &come), None);
        let go = change(info(true, Some(50)), info(false, Some(50)));
        assert!(trigger(&r, "connect.connected", json!(false), &go).is_some());
        let stay = change(info(true, Some(50)), info(true, Some(49)));
        assert_eq!(trigger(&r, "connect.connected", json!(true), &stay), None);
        let first = Event::ConnectChanged {
            before: None,
            now: Box::new(info(true, Some(50))),
        };
        assert_eq!(trigger(&r, "connect.connected", json!(true), &first), None);
    }

    #[test]
    fn battery_fires_on_crossing_with_both_known() {
        let r = crate::kinds::registry();
        let low = json!({"below": 15});
        let fire = |a: Option<u8>, b: Option<u8>| {
            trigger(
                &r,
                "connect.battery",
                low.clone(),
                &change(info(a.is_some(), a), info(b.is_some(), b)),
            )
        };
        assert!(fire(Some(15), Some(14)).is_some());
        assert_eq!(fire(Some(14), Some(13)), None);
        assert_eq!(
            fire(None, Some(10)),
            None,
            "coming in reach low is no crossing"
        );
        let full = change(info(true, Some(80)), info(true, Some(81)));
        assert!(trigger(&r, "connect.battery", json!({"above": 80}), &full).is_some());
    }

    #[test]
    fn conditions_read_the_state() {
        let r = crate::kinds::registry();
        let s = Event::slice(info(true, Some(10)));
        assert_eq!(cond(&r, "connect.connected", json!(true), &s), Some(true));
        assert_eq!(cond(&r, "connect.connected", json!(false), &s), Some(false));
        assert_eq!(
            cond(&r, "connect.battery", json!({"below": 15}), &s),
            Some(true)
        );
        let away = Event::slice(info(false, Some(10)));
        assert_eq!(
            cond(&r, "connect.battery", json!({"below": 15}), &away),
            Some(false),
            "an unreachable phone's old charge does not count"
        );
        assert_eq!(cond(&r, "connect.battery", json!({}), &Event::Flush), None);
    }
}

/// 108: a service of another install is asked to quit and started again at
/// once, its `bye` notwithstanding.
#[spectra_core::rt::test]
async fn another_install_is_restarted() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("p.sock");
    let listener = UnixListener::bind(&sock).unwrap();
    let bus = Bus::new();
    let (spawns, spawn) = counter();
    let (_, messages) = counter();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: sock.clone(),
            wanted: true,
            device: String::new(),
            spawn,
            messages,
            build: Build {
                exe: "/nix/store/new/bin/.spectra-connect-wrapped".into(),
                id: "2-2.0".into(),
            },
        },
    ));
    let (s, _) = listener.accept().await.unwrap();
    let mut lines = BufReader::new(s.clone()).lines();
    lines.next_line().await.unwrap();
    let mut w = s;
    w.write_all(
        b"{\"type\":\"hello\",\"version\":1,\"pid\":42,\"build\":\"1-1.0\",\"exe\":\"/nix/store/old/bin/.spectra-connect-wrapped\"}\n",
    )
    .await
    .unwrap();
    assert_eq!(
        lines.next_line().await.unwrap().unwrap(),
        r#"{"type":"quit"}"#
    );
    w.write_all(b"{\"type\":\"bye\"}\n").await.unwrap();
    drop((w, lines, listener));
    std::fs::remove_file(&sock).unwrap();
    spectra_core::rt::time::sleep(Duration::from_millis(800)).await;
    assert_eq!(spawns.load(Ordering::Relaxed), 1, "started again");
}

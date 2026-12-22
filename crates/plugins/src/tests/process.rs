//! Process plugins (tier 3) against the fake spawner: the program `vpnd`
//! plays a script and records what Spectra writes to its stdin.

use std::time::Duration;

use spectra_core::bus::Event;
use spectra_core::model::{CustomMode, Health, PluginOp};
use spectra_core::rt::time::timeout;

use super::fake::{Fake, Step, err, exit, out};
use super::{H, start_with};
use crate::config::{PluginEntry, Plugins};

const HELLO: &str = r#"{"type":"hello","name":"vpn","version":"0.1","api":"1"}"#;

fn plugins(on_demand: bool) -> Plugins {
    let mut p = Plugins::new();
    p.insert(
        "vpn".into(),
        PluginEntry {
            // A folder with no plugin.toml: never the user's own.
            src: Some("/nonexistent/spectra-test".into()),
            exec: Some("vpnd".into()),
            on_demand,
            settings: [("max".to_string(), serde_json::json!(5))].into(),
            ..Default::default()
        },
    );
    p
}

fn begin(f: Fake, placed: &[&str]) -> H {
    start_with(f, Vec::new(), plugins(false), placed)
}

async fn sent_until(h: &H, what: &str) {
    timeout(Duration::from_secs(60), async {
        while !h.fake.sent().iter().any(|l| l.contains(what)) {
            spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
        }
    })
    .await
    .unwrap_or_else(|_| panic!("never sent {what}: {:?}", h.fake.sent()));
}

#[spectra_core::rt::test(paused)]
async fn handshake_state_click_and_menu_round_trips() {
    let f = Fake::default();
    f.script(
        "vpnd",
        vec![
            out(r#"{"type":"state","text":"early"}"#),
            out(HELLO),
            Step::Await("welcome".into()),
            out(r#"{"type":"state","text":"home","icon":"vpn_lock","private":true,"later":1}"#),
            Step::Await(r#""type":"click""#.into()),
            out(r#"{"type":"state","text":"work","private":true}"#),
            out(r#"{"type":"menu","rows":[{"id":"h","label":"home"},{"id":"w","label":"work","checked":true}]}"#),
            Step::Await(r#""type":"pick""#.into()),
            out(r#"{"type":"something_later"}"#),
            out(r#"{"type":"health","ok":false,"reason":"nmcli is slow"}"#),
        ],
    );
    let mut h = begin(f, &["plugin:vpn"]);
    let p = h
        .until(|p| p.modules.get("vpn").is_some_and(|m| m.text == "home"))
        .await;
    assert_eq!(p.list[0].program, Some(CustomMode::Running));
    assert_eq!(p.list[0].health, Health::Running);
    let m = &p.modules["vpn"];
    assert!(m.private && !m.menu);
    assert_eq!(m.actions.len(), 5);
    let welcome = &h.fake.sent()[0];
    assert!(welcome.contains(r#""type":"welcome""#), "{welcome}");
    assert!(welcome.contains(r#""max":5"#) && welcome.contains(r#""sharing":false"#));
    h.send(PluginOp::Click, None);
    let p = h
        .until(|p| {
            p.modules
                .get("vpn")
                .is_some_and(|m| m.text == "work" && m.rows.len() == 2)
        })
        .await;
    assert!(p.modules["vpn"].menu && p.modules["vpn"].rows[1].checked);
    assert!(
        h.fake
            .sent()
            .iter()
            .any(|l| l.contains(r#""button":"left""#))
    );
    h.send(PluginOp::Pick, Some(1));
    sent_until(&h, r#""id":"w""#).await;
    h.until(|p| p.list[0].reason == "nmcli is slow").await;
    assert_eq!(h.fake.starts("vpnd"), 1);
}

#[spectra_core::rt::test(paused)]
async fn a_newer_api_is_incompatible_and_never_retried() {
    let f = Fake::default();
    f.script(
        "vpnd",
        vec![out(r#"{"type":"hello","name":"vpn","api":"2.0"}"#)],
    );
    let mut h = begin(f, &["plugin:vpn"]);
    let p = h.until(|p| p.list[0].health == Health::Incompatible).await;
    assert!(
        p.list[0].reason.contains("needs api 2.0"),
        "{}",
        p.list[0].reason
    );
    assert!(p.failing);
    assert!(h.fake.sent().iter().any(|l| l.contains(r#""type":"stop""#)));
    spectra_core::rt::time::sleep(Duration::from_secs(600)).await;
    assert_eq!(h.fake.starts("vpnd"), 1);
}

#[spectra_core::rt::test(paused)]
async fn a_crash_backs_off_then_stops_with_one_notice() {
    let f = Fake::default();
    f.script("vpnd", vec![out(HELLO), err("vpnd: boom"), exit(1)]);
    let mut h = begin(f, &["plugin:vpn"]);
    let p = h.until(|p| p.list[0].health == Health::BackingOff).await;
    assert!(
        p.list[0].reason.contains("(exit 1): vpnd: boom"),
        "{}",
        p.list[0].reason
    );
    let mut notices = 0;
    timeout(Duration::from_secs(600), async {
        loop {
            match h.rx.recv().await {
                Ok(Event::NoticeActions { tag, .. }) => {
                    assert_eq!(tag, "plugin:vpn");
                    notices += 1;
                }
                Ok(Event::Slice(s))
                    if s.get::<spectra_core::model::PluginsInfo>()
                        .is_some_and(|p| p.list[0].health == Health::Stopped) =>
                {
                    return;
                }
                _ => {}
            }
        }
    })
    .await
    .unwrap();
    // The notice may trail the state by one event.
    let _ = timeout(Duration::from_secs(1), async {
        while notices == 0 {
            if let Ok(Event::NoticeActions { .. }) = h.rx.recv().await {
                notices += 1;
            }
        }
    })
    .await;
    assert_eq!(notices, 1);
    assert_eq!(h.fake.starts("vpnd"), 6, "the first run and five tries");
    h.send(PluginOp::Restart, None);
    h.until(|p| p.list[0].health != Health::Stopped).await;
    assert_eq!(h.fake.starts("vpnd"), 7);
}

#[spectra_core::rt::test(paused)]
async fn no_hello_fails_the_run() {
    let f = Fake::default();
    f.script("vpnd", vec![out("not json")]);
    let mut h = begin(f, &["plugin:vpn"]);
    let p = h.until(|p| p.list[0].health == Health::BackingOff).await;
    assert!(p.list[0].reason.contains("no hello within 10 s"));
}

#[spectra_core::rt::test(paused)]
async fn sharing_notices_and_stop() {
    let f = Fake::default();
    let notify = r#"{"type":"notify","summary":"VPN down","body":"home"}"#;
    f.script(
        "vpnd",
        vec![
            out(HELLO),
            out(r#"{"type":"state","text":"home","private":true}"#),
            out(notify),
            out(notify),
            out(notify),
            out(notify),
        ],
    );
    let mut h = begin(f, &["plugin:vpn"]);
    let p = h.until(|p| p.modules.contains_key("vpn")).await;
    assert!(p.modules["vpn"].private, "the shell hides it while sharing");
    h.bus.publish(Event::ShareHold(true));
    sent_until(&h, r#"{"type":"sharing","on":true}"#).await;
    h.bus.publish(Event::ShareHold(false));
    sent_until(&h, r#"{"type":"sharing","on":false}"#).await;
    let mut n = 0;
    let _ = timeout(Duration::from_secs(5), async {
        loop {
            if let Ok(Event::Notice { summary, .. }) = h.rx.recv().await {
                assert_eq!(summary, "vpn: VPN down");
                n += 1;
            }
        }
    })
    .await;
    assert_eq!(n, 3, "rate limited to 3 a minute");
    h.bus.publish(Event::Flush);
    sent_until(&h, r#"{"type":"stop"}"#).await;
}

#[spectra_core::rt::test(paused)]
async fn on_demand_waits_for_its_entry() {
    let f = Fake::default();
    let mut h = start_with(f, Vec::new(), plugins(true), &[]);
    let p = h.until(|p| !p.list.is_empty()).await;
    assert_eq!(p.list[0].health, Health::Off);
    assert!(p.list[0].detail.contains("on demand"));
    spectra_core::rt::time::sleep(Duration::from_secs(5)).await;
    assert_eq!(h.fake.starts("vpnd"), 0);
    // Not on demand: it runs unplaced (e.g. one that only notifies).
    let f = Fake::default();
    f.script("vpnd", vec![out(HELLO)]);
    let mut h = start_with(f, Vec::new(), plugins(false), &[]);
    h.until(|p| p.list[0].health == Health::Running).await;
}

fn folder(root: &std::path::Path, name: &str, toml: &str) -> (String, PluginEntry) {
    let dir = root.join(name);
    std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(dir.join("plugin.toml"), toml).unwrap();
    std::fs::write(dir.join("Bar.qml"), "import QtQuick\nItem {}\n").unwrap();
    let e = PluginEntry {
        src: Some(dir.display().to_string()),
        ..Default::default()
    };
    (name.to_string(), e)
}

#[spectra_core::rt::test(paused)]
async fn a_program_a_look_and_both() {
    let d = tempfile::tempdir().unwrap();
    let head = |n: &str| format!("name = \"{n}\"\nversion = \"1\"\napi = \"1.1\"\n");
    let prog = "[program]\nexec = \"vpnd\"\nmode = \"running\"\n";
    let look = "[look]\nbar = \"Bar.qml\"\n";
    let p: Plugins = [
        folder(d.path(), "svc", &(head("svc") + prog)),
        folder(d.path(), "ws", &(head("ws") + look)),
        folder(d.path(), "disk", &(head("disk") + prog + look)),
    ]
    .into();
    let f = Fake::default();
    let at = |n: &str| format!("cd {} && vpnd", d.path().join(n).display());
    f.script(&at("svc"), vec![out(HELLO)]);
    f.script(
        &at("disk"),
        vec![
            out(HELLO),
            Step::Await("welcome".into()),
            out(r#"{"type":"state","text":"81%","data":{"mounts":[{"path":"/","used":81}]}}"#),
            Step::Await(r#""type":"message""#.into()),
            out(r#"{"type":"log","text":"opened"}"#),
        ],
    );
    let placed = ["plugin:svc", "plugin:ws", "plugin:disk"];
    let mut h = start_with(f, Vec::new(), p, &placed);
    let p = h
        .until(|p| p.modules.get("disk").is_some_and(|m| !m.data.is_null()))
        .await;
    let s = |n: &str| p.list.iter().find(|s| s.name == n).unwrap().clone();
    assert_eq!(
        (s("svc").program, s("svc").look),
        (Some(CustomMode::Running), false)
    );
    assert_eq!((s("ws").program, s("ws").look), (None, true));
    assert_eq!(
        (s("disk").program, s("disk").look),
        (Some(CustomMode::Running), true)
    );
    assert!(p.qml.contains_key("ws") && p.qml.contains_key("disk") && !p.qml.contains_key("svc"));
    assert_eq!(p.modules["disk"].data["mounts"][0]["used"], 81);
    // The look loaded: the program's health stays the plugin's.
    h.bus
        .publish(Event::Client(spectra_core::protocol::ClientMsg::Plugin {
            op: PluginOp::Loaded,
            name: "disk".into(),
            row: None,
            slot: Some("bar".into()),
            text: None,
            id: None,
            argv: vec![],
        }));
    h.bus
        .publish(Event::Client(spectra_core::protocol::ClientMsg::Plugin {
            op: PluginOp::Send,
            name: "disk".into(),
            row: None,
            slot: None,
            text: Some(r#"{"open":"/"}"#.into()),
            id: None,
            argv: vec![],
        }));
    sent_until(&h, r#"{"type":"message","data":{"open":"/"}}"#).await;
    assert_eq!(h.fake.starts(&at("svc")), 1);
}

#[spectra_core::rt::test(paused)]
async fn a_failed_look_stops_its_program_until_a_restart() {
    let d = tempfile::tempdir().unwrap();
    let toml = "name = \"disk\"\nversion = \"1\"\napi = 1\n[program]\nexec = \"vpnd\"\nmode = \"running\"\n[look]\nbar = \"Bar.qml\"\n";
    let p: Plugins = [folder(d.path(), "disk", toml)].into();
    let f = Fake::default();
    let at = format!("cd {} && vpnd", d.path().join("disk").display());
    f.script(
        &at,
        vec![
            out(HELLO),
            Step::Await("welcome".into()),
            out(r#"{"type":"state","text":"1"}"#),
        ],
    );
    let mut h = start_with(f, Vec::new(), p, &["plugin:disk"]);
    h.until(|p| p.list[0].health == Health::Running && p.modules.contains_key("disk"))
        .await;
    let ask = |op: PluginOp, text: Option<&str>| {
        Event::Client(spectra_core::protocol::ClientMsg::Plugin {
            op,
            name: "disk".into(),
            row: None,
            slot: Some("bar".into()),
            text: text.map(String::from),
            id: None,
            argv: vec![],
        })
    };
    h.bus
        .publish(ask(PluginOp::Failed, Some("Bar.qml:1:1: oops")));
    let p = h.until(|p| p.list[0].health == Health::Stopped).await;
    assert!(!p.modules.contains_key("disk"), "the entry hides");
    sent_until(&h, r#""type":"stop""#).await;
    h.bus.publish(ask(PluginOp::Restart, None));
    h.until(|p| p.list[0].health == Health::Running && p.modules.contains_key("disk"))
        .await;
    assert_eq!(h.fake.starts(&at), 2);
}

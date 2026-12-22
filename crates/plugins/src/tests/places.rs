//! Launcher commands and the window (185) through the real loop: a
//! running program's announced commands, `[[commands]]` of each action,
//! the shell's asks and the window's opening.

use std::time::Duration;

use spectra_core::bus::Event;
use spectra_core::model::{CommandAction, PluginOp, PluginsInfo};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::time::timeout;

use super::fake::{Fake, Step, out};
use super::{H, start_with};
use crate::config::{PluginEntry, Plugins};

fn op(h: &H, op: PluginOp, name: &str, text: &str) {
    h.bus.publish(Event::Client(ClientMsg::Plugin {
        op,
        name: name.into(),
        row: None,
        slot: None,
        text: Some(text.into()),
        id: None,
        argv: vec![],
    }));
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

const TOML: &str = r#"name = "vpn"
version = "1"
api = "1.2"
[program]
exec = "vpnd"
mode = "running"
[look]
bar = "Bar.qml"
window = "Window.qml"
[window]
title = "VPN"
[[commands]]
id = "off"
name = "Disconnect"
send = { off = true }
[[commands]]
id = "now"
name = "Check now"
exec = "./check"
[[commands]]
id = "open"
name = "Open VPN"
open = "window"
"#;

#[spectra_core::rt::test(paused)]
async fn commands_of_each_kind_and_the_window() {
    let d = tempfile::tempdir().unwrap();
    let dir = d.path().join("vpn");
    std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(dir.join("plugin.toml"), TOML).unwrap();
    for f in ["Bar.qml", "Window.qml"] {
        std::fs::write(dir.join(f), "import QtQuick\nItem {}\n").unwrap();
    }
    let p: Plugins = [(
        "vpn".to_string(),
        PluginEntry {
            src: Some(dir.display().to_string()),
            ..Default::default()
        },
    )]
    .into();
    let at = |c: &str| format!("cd {} && {c}", dir.display());
    let f = Fake::default();
    f.script(
        &at("vpnd"),
        vec![
            out(r#"{"type":"hello","name":"vpn","version":"1","api":"1.2"}"#),
            Step::Await("welcome".into()),
            out(r#"{"type":"state","text":"off"}"#),
            out(r#"{"type":"commands","commands":[{"id":"connect-home","name":"Connect Home","state":"on"}]}"#),
            Step::Await(r#""type":"command""#.into()),
            Step::Await(r#""type":"window""#.into()),
        ],
    );
    f.script(&at("./check"), vec![out("ok")]);
    let mut h = start_with(f, Vec::new(), p, &["plugin:vpn"]);
    let ids = |p: &PluginsInfo| p.commands.iter().map(|c| c.id.clone()).collect::<Vec<_>>();
    let p = h.until(|p| ids(p).len() == 4).await;
    assert_eq!(ids(&p), ["off", "now", "open", "connect-home"]);
    assert_eq!(p.commands[3].state, "on");
    assert_eq!(p.qml["vpn"].window.as_ref().unwrap().title, "VPN");

    // An announced one goes back to the program; a fixed send is a message.
    op(&h, PluginOp::Command, "vpn", "connect-home");
    sent_until(&h, r#"{"type":"command","id":"connect-home"}"#).await;
    op(&h, PluginOp::Command, "vpn", "off");
    sent_until(&h, r#"{"type":"message","data":{"off":true}}"#).await;
    // exec runs in the folder; open asks the shell.
    op(&h, PluginOp::Command, "vpn", "now");
    op(&h, PluginOp::Command, "vpn", "open");
    let p = h.until(|p| p.ask.is_some()).await;
    let ask = p.ask.unwrap();
    assert_eq!(
        (ask.plugin.as_str(), ask.command.as_str(), ask.action),
        ("vpn", "open", CommandAction::Window)
    );
    assert_eq!(h.fake.starts(&at("./check")), 1);
    op(&h, PluginOp::Window, "vpn", "open");
    sent_until(&h, r#"{"type":"window","open":true}"#).await;
    // Unknown ids are dropped (logged), nothing breaks.
    op(&h, PluginOp::Command, "vpn", "nope");
}

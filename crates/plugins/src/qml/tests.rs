//! Registration (manifest, placement, lint) and the loop's QML ops and
//! calls against the fake spawner.

use std::collections::HashSet;
use std::path::Path;
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Health, PluginCall, PluginOp, PluginOut, PluginsInfo, ReplyTo};
use spectra_core::protocol::{ClientMsg, ServerMsg};
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::timeout;

use crate::config::{PluginEntry, Plugins};
use crate::load::read as register;
use crate::run::{Setup, run};
use crate::tests::fake::{Fake, Step, err, exit, out};

const BAR: &str = "import QtQuick\nimport Spectra\nItem {}\n";

fn plugin(root: &Path, name: &str, api: &str, files: &[(&str, &str)]) -> PluginEntry {
    let dir = root.join(name);
    std::fs::create_dir_all(&dir).unwrap();
    let slots: String = files
        .iter()
        .filter_map(|(f, _)| {
            let slot = f.strip_suffix(".qml")?.to_lowercase();
            Some(format!("{slot} = \"{f}\"\n"))
        })
        .collect();
    std::fs::write(
        dir.join("plugin.toml"),
        format!("name = \"{name}\"\nversion = \"0.2.0\"\napi = \"{api}\"\n[look]\n{slots}"),
    )
    .unwrap();
    for (f, text) in files {
        std::fs::write(dir.join(f), text).unwrap();
    }
    PluginEntry {
        src: Some(dir.display().to_string()),
        ..Default::default()
    }
}

fn placed(e: &[&str]) -> HashSet<String> {
    e.iter().map(|s| s.to_string()).collect()
}

#[test]
fn a_placed_plugin_is_handed_to_the_shell() {
    let d = tempfile::tempdir().unwrap();
    let e = plugin(
        d.path(),
        "ws",
        "1",
        &[("Bar.qml", BAR), ("Popout.qml", BAR)],
    );
    let r = register("ws", &e, &placed(&["plugin:ws"]), &d.path().join("logs"));
    assert_eq!(r.status.health, Health::Starting);
    assert!(r.status.look && r.status.program.is_none());
    assert_eq!(r.status.slots, ["bar", "popout"]);
    assert_eq!(r.status.api.as_deref(), Some("1"));
    assert_eq!(r.status.detail, "v0.2.0");
    assert!(r.status.placed);
    let q = r.look.unwrap();
    assert!(q.slots["bar"].ends_with("/ws/Bar.qml"));
    assert_eq!(q.rev, 0);
    // Placed nowhere, or off: registered, not loaded.
    let off = register("ws", &e, &placed(&[]), &d.path().join("logs"));
    assert_eq!((off.status.health, off.look.is_none()), (Health::Off, true));
    let disabled = PluginEntry {
        enable: false,
        ..e.clone()
    };
    let r = register(
        "ws",
        &disabled,
        &placed(&["plugin:ws"]),
        &d.path().join("logs"),
    );
    assert_eq!(
        (r.status.health, r.status.reason.as_str()),
        (Health::Off, "enable = false")
    );
}

#[test]
fn a_widget_is_placed_by_its_table() {
    let d = tempfile::tempdir().unwrap();
    let mut e = plugin(d.path(), "clock", "1.0", &[("Widget.qml", BAR)]);
    let logs = d.path().join("logs");
    assert_eq!(
        register("clock", &e, &placed(&[]), &logs).status.health,
        Health::Off
    );
    e.widget = Some(Default::default());
    let r = register("clock", &e, &placed(&[]), &logs);
    assert_eq!(r.status.health, Health::Starting);
    assert!(r.look.unwrap().widget.is_some());
    let r = register(
        "clock",
        &PluginEntry { widget: None, ..e },
        &placed(&["plugin:clock"]),
        &logs,
    );
    assert_eq!(
        r.status.reason,
        "placed in the bar, but it has no bar slot and no program"
    );
}

#[test]
fn checks_refuse_with_a_reason() {
    let d = tempfile::tempdir().unwrap();
    let logs = d.path().join("logs");
    let on = placed(&["plugin:io", "plugin:new", "plugin:gone", "plugin:nofile"]);
    let io = plugin(
        d.path(),
        "io",
        "1",
        &[("Bar.qml", "import QtQuick\nimport Quickshell.Io\nItem {}\n")],
    );
    let r = register("io", &io, &on, &logs);
    assert_eq!(r.status.health, Health::Stopped);
    assert_eq!(
        r.status.reason,
        "refused: Bar.qml:2: imports Quickshell.Io (unsafe_imports = true allows it)"
    );
    assert!(r.look.is_none());
    let std = std::fs::read_to_string(logs.join("io.log")).unwrap();
    assert!(std.contains("not loaded: refused"), "{std}");
    let unsafe_ok = PluginEntry {
        unsafe_imports: true,
        ..io
    };
    assert!(register("io", &unsafe_ok, &on, &logs).look.is_some());
    let new = plugin(d.path(), "new", "1.4", &[("Bar.qml", BAR)]);
    let r = register("new", &new, &on, &logs);
    assert_eq!(r.status.health, Health::Incompatible);
    assert_eq!(r.status.reason, "needs api 1.4; this Spectra has 1.2");
    let gone = PluginEntry {
        src: Some(d.path().join("nope").display().to_string()),
        ..Default::default()
    };
    assert!(
        register("gone", &gone, &on, &logs)
            .status
            .reason
            .starts_with("no folder")
    );
    let nofile = plugin(d.path(), "nofile", "1", &[("Bar.qml", BAR)]);
    std::fs::remove_file(d.path().join("nofile/Bar.qml")).unwrap();
    let r = register("nofile", &nofile, &on, &logs);
    assert_eq!(r.status.reason, "look.bar: no file Bar.qml");
    let proc = d.path().join("svc");
    std::fs::create_dir_all(&proc).unwrap();
    std::fs::write(
        proc.join("plugin.toml"),
        "name = \"svc\"\nversion = \"1\"\napi = 1\n[program]\nexec = \"./svc\"\nmode = \"running\"\n",
    )
    .unwrap();
    let e = PluginEntry {
        src: Some(proc.display().to_string()),
        ..Default::default()
    };
    let r = register("svc", &e, &on, &logs);
    assert_eq!(
        r.status.program,
        Some(spectra_core::model::CustomMode::Running)
    );
    assert!(r.look.is_none() && !r.status.look);
    assert_eq!(
        r.program.unwrap().line("./svc"),
        format!("cd {} && ./svc", proc.display())
    );
}

#[test]
fn slot_files_stay_in_the_folder() {
    let d = tempfile::tempdir().unwrap();
    let e = plugin(d.path(), "ws", "1", &[("Bar.qml", BAR)]);
    std::fs::write(
        d.path().join("ws/plugin.toml"),
        "name = \"ws\"\nversion = \"1\"\napi = 1\n[look]\nbar = \"../x/Bar.qml\"\n",
    )
    .unwrap();
    let r = register("ws", &e, &placed(&["plugin:ws"]), &d.path().join("logs"));
    assert_eq!(
        r.status.reason,
        "look.bar: \"../x/Bar.qml\" must be a .qml file in the folder"
    );
}

struct H {
    bus: Bus,
    rx: spectra_core::rt::sync::broadcast::Receiver<Event>,
    fake: Fake,
    dir: tempfile::TempDir,
    _task: spectra_core::rt::JoinHandle<anyhow::Result<()>>,
}

fn start(fake: Fake) -> H {
    let dir = tempfile::tempdir().unwrap();
    let mut plugins = Plugins::new();
    plugins.insert(
        "ws".into(),
        plugin(dir.path(), "ws", "1", &[("Bar.qml", BAR)]),
    );
    let bus = Bus::new();
    let rx = bus.subscribe();
    let task = spectra_core::rt::spawn(run(
        bus.clone(),
        Setup {
            custom: vec![],
            plugins,
            placed: placed(&["plugin:ws"]),
            spawner: Arc::new(fake.clone()),
            log_dir: dir.path().join("logs"),
            copies: dir.path().join("copies"),
        },
    ));
    H {
        bus,
        rx,
        fake,
        dir,
        _task: task,
    }
}

impl H {
    async fn until(&mut self, ok: impl Fn(&PluginsInfo) -> bool) -> PluginsInfo {
        timeout(Duration::from_secs(600), async {
            loop {
                if let Ok(Event::Slice(s)) = self.rx.recv().await
                    && let Some(p) = s.get::<PluginsInfo>()
                    && ok(p)
                {
                    return p.clone();
                }
            }
        })
        .await
        .expect("the state came")
    }

    fn op(&self, op: PluginOp, slot: &str, text: Option<&str>, id: Option<u64>) {
        self.bus.publish(Event::Client(ClientMsg::Plugin {
            op,
            name: "ws".into(),
            row: None,
            slot: Some(slot.into()),
            text: text.map(Into::into),
            id,
            argv: vec![],
        }));
    }

    fn call(&self, op: PluginOp, id: u64, argv: &[&str]) -> mpsc::UnboundedReceiver<ServerMsg> {
        let (tx, rx) = mpsc::unbounded_channel();
        self.bus.publish(Event::PluginCall(PluginCall {
            name: "ws".into(),
            id,
            op,
            argv: argv.iter().map(|s| s.to_string()).collect(),
            reply: ReplyTo(Arc::new(tx)),
        }));
        rx
    }
}

fn hl(p: &PluginsInfo) -> Health {
    p.list[0].health
}

#[spectra_core::rt::test(paused)]
async fn load_reports_become_health() {
    let mut h = start(Fake::default());
    let p = h.until(|p| !p.qml.is_empty()).await;
    assert_eq!(hl(&p), Health::Starting);
    h.op(PluginOp::Loaded, "bar", None, None);
    h.until(|p| hl(p) == Health::Running).await;
    h.op(
        PluginOp::Failed,
        "popout",
        Some("Popout.qml:3:1: Syntax error"),
        None,
    );
    // The one notice (published before the new state).
    timeout(Duration::from_secs(5), async {
        loop {
            if let Ok(Event::NoticeActions { summary, .. }) = h.rx.recv().await {
                assert_eq!(summary, "Plugin ws stopped");
                return;
            }
        }
    })
    .await
    .unwrap();
    let p = h.until(|p| hl(p) == Health::Stopped).await;
    assert_eq!(p.list[0].reason, "popout: Popout.qml:3:1: Syntax error");
    assert!(p.failing);
    assert!(p.qml.contains_key("ws"), "the slot keeps its placeholder");
    // A later load of another slot doesn't hide the failure.
    h.op(PluginOp::Loaded, "bar", None, None);
    h.op(
        PluginOp::LogLine,
        "bar",
        Some("hello from the plugin"),
        None,
    );
    h.op(PluginOp::Restart, "bar", None, None);
    let p = h
        .until(|p| p.qml.get("ws").is_some_and(|q| q.rev == 1) && hl(p) != Health::Stopped)
        .await;
    assert_eq!(hl(&p), Health::Starting);
    // From a fresh copy, so the engine compiles its helpers anew too.
    let bar = &p.qml["ws"].slots["bar"];
    assert!(
        bar.ends_with("/copies/ws/1/Bar.qml") && std::path::Path::new(bar).is_file(),
        "{bar}"
    );
    let log = std::fs::read_to_string(h.dir.path().join("logs/ws.log")).unwrap();
    assert!(
        log.contains("hello from the plugin") && log.contains("restart"),
        "{log}"
    );
}

#[spectra_core::rt::test(paused)]
async fn run_and_stream_answer_the_caller() {
    let f = Fake::default();
    f.script(
        "exec 'hyprctl' 'version'",
        vec![out("v1"), err("warn"), out("v2"), exit(3)],
    );
    f.script(
        "exec 'tail' '-f'",
        vec![
            out("a"),
            Step::Sleep(Duration::from_secs(1)),
            out("b"),
            Step::Sleep(Duration::from_secs(10)),
            out("c"),
        ],
    );
    let mut h = start(f);
    h.until(|p| !p.qml.is_empty()).await;
    let mut rx = h.call(PluginOp::Run, 1, &["hyprctl", "version"]);
    match rx.recv().await.unwrap() {
        ServerMsg::PluginOut(PluginOut {
            id,
            lines,
            done,
            code,
            ..
        }) => {
            assert_eq!(
                (id, lines, done, code),
                (1, vec!["v1".into(), "v2".into()], true, Some(3))
            );
        }
        m => panic!("{m:?}"),
    }
    let mut s = h.call(PluginOp::Stream, 2, &["tail", "-f"]);
    for want in ["a", "b"] {
        match s.recv().await.unwrap() {
            ServerMsg::PluginOut(PluginOut { lines, done, .. }) => {
                assert_eq!((lines[0].as_str(), done), (want, false))
            }
            m => panic!("{m:?}"),
        }
    }
    h.op(PluginOp::Stop, "bar", None, Some(2));
    assert!(
        timeout(Duration::from_secs(30), s.recv()).await.is_err(),
        "stopped: no \"c\""
    );
    assert_eq!(h.fake.starts("exec 'tail' '-f'"), 1);
    let log = std::fs::read_to_string(h.dir.path().join("logs/ws.log")).unwrap();
    assert!(
        log.contains("warn") && log.contains("hyprctl: exit 3"),
        "{log}"
    );
    // Another name is refused.
    let (tx, mut rx) = mpsc::unbounded_channel();
    h.bus.publish(Event::PluginCall(PluginCall {
        name: "other".into(),
        id: 9,
        op: PluginOp::Run,
        argv: vec!["true".into()],
        reply: ReplyTo(Arc::new(tx)),
    }));
    match rx.recv().await.unwrap() {
        ServerMsg::PluginOut(PluginOut { error, .. }) => {
            assert_eq!(error.as_deref(), Some("not a loaded QML plugin"))
        }
        m => panic!("{m:?}"),
    }
}

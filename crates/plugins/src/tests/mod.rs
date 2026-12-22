//! The loop against the fake spawner, on virtual time.

pub(crate) mod fake;
mod places;
mod process;

use std::collections::HashSet;
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{CustomMode, CustomModule, Health, PluginOp, PluginsInfo};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::time::timeout;

use crate::run::{Setup, run};
use fake::{Fake, Step, err, exit, out};

struct H {
    bus: Bus,
    rx: Receiver<Event>,
    fake: Fake,
    _dir: tempfile::TempDir,
    _task: spectra_core::rt::JoinHandle<anyhow::Result<()>>,
}

fn vpn(mode: CustomMode) -> CustomModule {
    CustomModule {
        name: "vpn".into(),
        exec: "status".into(),
        mode,
        interval: 10,
        on_click: Some("next".into()),
        menu: Some("list".into()),
        private: true,
        ..Default::default()
    }
}

fn start(fake: Fake, custom: Vec<CustomModule>, placed: &[&str]) -> H {
    start_with(fake, custom, Default::default(), placed)
}

fn start_with(
    fake: Fake,
    custom: Vec<CustomModule>,
    plugins: crate::config::Plugins,
    placed: &[&str],
) -> H {
    let bus = Bus::new();
    let rx = bus.subscribe();
    let dir = tempfile::tempdir().unwrap();
    let task = spectra_core::rt::spawn(run(
        bus.clone(),
        Setup {
            custom,
            plugins,
            placed: placed.iter().map(|s| s.to_string()).collect::<HashSet<_>>(),
            spawner: Arc::new(fake.clone()),
            log_dir: dir.path().join("plugins"),
            copies: dir.path().join("copies"),
        },
    ));
    H {
        bus,
        rx,
        fake,
        _dir: dir,
        _task: task,
    }
}

impl H {
    /// The next `state.plugins` that `ok` accepts.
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

    fn send(&self, op: PluginOp, row: Option<usize>) {
        self.bus.publish(Event::Client(ClientMsg::Plugin {
            op,
            name: "vpn".into(),
            row,
            slot: None,
            text: None,
            id: None,
            argv: vec![],
        }));
    }
}

fn health(p: &PluginsInfo) -> Health {
    p.list[0].health
}

#[spectra_core::rt::test(paused)]
async fn a_stream_shows_each_line_and_skips_bad_ones() {
    let f = Fake::default();
    f.script(
        "status",
        vec![
            out(r#"{"version":1}"#),
            out(r#"{"text":"home","icon":"vpn_lock","state":"on"}"#),
            Step::Sleep(Duration::from_secs(1)),
            out("{broken"),
            Step::Sleep(Duration::from_secs(1)),
            out(r#"{"text":"work","state":"busy"}"#),
        ],
    );
    let mut h = start(f, vec![vpn(CustomMode::Stream)], &["custom:vpn"]);
    let p = h
        .until(|p| p.modules.get("vpn").is_some_and(|m| m.text == "home"))
        .await;
    assert_eq!(health(&p), Health::Running);
    let m = &p.modules["vpn"];
    assert!(m.private && m.menu);
    assert_eq!(m.actions, ["click"]);
    let p = h.until(|p| !p.list[0].reason.is_empty()).await;
    assert_eq!(p.modules["vpn"].text, "home", "a bad line keeps the value");
    h.until(|p| p.modules.get("vpn").is_some_and(|m| m.text == "work"))
        .await;
}

#[spectra_core::rt::test(paused)]
async fn a_crash_hides_backs_off_stops_and_tells_once() {
    let f = Fake::default();
    f.script(
        "status",
        vec![out("up"), err("wg0: no such device"), exit(1)],
    );
    let mut h = start(f, vec![vpn(CustomMode::Stream)], &["custom:vpn"]);
    let p = h.until(|p| health(p) == Health::BackingOff).await;
    assert!(p.modules.is_empty(), "PE2: hidden");
    assert_eq!(p.list[0].retry_s, Some(1));
    assert!(p.list[0].reason.contains("exit 1"), "{}", p.list[0].reason);
    assert!(
        p.list[0]
            .tail
            .iter()
            .any(|l| l.ends_with("wg0: no such device"))
    );
    let mut notices = 0;
    let p = timeout(Duration::from_secs(600), async {
        loop {
            match h.rx.recv().await {
                Ok(Event::NoticeActions { tag, actions, .. }) => {
                    assert_eq!(tag, "plugin:vpn");
                    assert_eq!(actions[0].0, "log");
                    notices += 1;
                }
                Ok(Event::Slice(s)) => {
                    if let Some(p) = s.get::<PluginsInfo>()
                        && p.list[0].health == Health::Stopped
                    {
                        return p.clone();
                    }
                }
                _ => {}
            }
        }
    })
    .await
    .unwrap();
    assert!(p.failing);
    assert!(p.list[0].reason.contains("gave up after 5 tries"));
    assert_eq!(h.fake.starts("status"), 6, "the first run and five tries");
    // Nothing more on its own; the notice came once.
    let more = timeout(Duration::from_secs(3600), async {
        loop {
            if let Ok(Event::NoticeActions { .. }) = h.rx.recv().await {
                return;
            }
        }
    })
    .await;
    assert!(more.is_err());
    assert_eq!(notices, 1, "one notice, at the stop");
    assert_eq!(h.fake.starts("status"), 6);
    h.send(PluginOp::Restart, None);
    h.until(|p| health(p) == Health::Starting || health(p) == Health::Running)
        .await;
    assert_eq!(h.fake.starts("status"), 7);
}

#[spectra_core::rt::test(paused)]
async fn interval_runs_clicks_refresh_and_the_menu_picks() {
    let f = Fake::default();
    f.script("status", vec![out("off"), exit(0)]);
    f.script(
        "list",
        vec![
            out(r#"{"label":"home","checked":true,"exec":"up home"}"#),
            out(r#"{"label":"work","exec":"up work"}"#),
            exit(0),
        ],
    );
    let mut h = start(f, vec![vpn(CustomMode::Interval)], &["custom:vpn"]);
    h.until(|p| p.modules.get("vpn").is_some_and(|m| m.text == "off"))
        .await;
    assert_eq!(h.fake.starts("status"), 1);
    h.send(PluginOp::Click, None);
    timeout(Duration::from_secs(5), async {
        while h.fake.starts("status") < 2 {
            spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
        }
    })
    .await
    .expect("a click runs it again at once");
    assert_eq!(h.fake.starts("next"), 1);
    h.send(PluginOp::Menu, None);
    let p = h
        .until(|p| p.modules.get("vpn").is_some_and(|m| m.rows.len() == 2))
        .await;
    assert!(p.modules["vpn"].rows[0].checked);
    h.send(PluginOp::Pick, Some(1));
    timeout(Duration::from_secs(5), async {
        while h.fake.starts("up work") < 1 || h.fake.starts("list") < 2 {
            spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
        }
    })
    .await
    .expect("the row's exec, then the menu again");
    // The interval goes on: 10 s later it runs again.
    let before = h.fake.starts("status");
    spectra_core::rt::time::sleep(Duration::from_secs(11)).await;
    assert!(h.fake.starts("status") > before);
}

#[spectra_core::rt::test(paused)]
async fn unplaced_newer_format_and_the_notice_buttons() {
    let f = Fake::default();
    f.script("status", vec![out(r#"{"version":2}"#)]);
    let other = CustomModule {
        name: "mail".into(),
        exec: "count".into(),
        ..Default::default()
    };
    let mut h = start(f, vec![vpn(CustomMode::Stream), other], &["custom:vpn"]);
    let p = h.until(|p| health(p) == Health::Incompatible).await;
    assert!(p.list[0].reason.contains("format 2"));
    assert_eq!(p.list[1].health, Health::Off);
    assert!(!p.list[1].placed);
    assert_eq!(h.fake.starts("count"), 0);
    h.bus.publish(Event::NoticeInvoked {
        tag: "plugin:vpn".into(),
        action: "settings".into(),
    });
    h.bus.publish(Event::NoticeInvoked {
        tag: "plugin:vpn".into(),
        action: "log".into(),
    });
    timeout(Duration::from_secs(5), async {
        loop {
            if let Ok(Event::Client(ClientMsg::Settings { page })) = h.rx.recv().await {
                assert_eq!(page.as_deref(), Some("plugins"));
                return;
            }
        }
    })
    .await
    .unwrap();
    timeout(Duration::from_secs(5), async {
        while h.fake.detached().is_empty() {
            spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
        }
    })
    .await
    .unwrap();
    let d = h.fake.detached();
    assert_eq!(d[0][0], "xdg-open");
    assert!(d[0][1].ends_with("plugins/vpn.log"));
}

#[spectra_core::rt::test(paused)]
async fn an_inline_one_placed_as_plugin_runs_again_on_a_look_message() {
    let f = Fake::default();
    f.script(
        "status",
        vec![out(r#"{"text":"1","data":{"n":1}}"#), exit(0)],
    );
    let mut h = start(f, vec![vpn(CustomMode::Interval)], &["plugin:vpn"]);
    let p = h
        .until(|p| p.modules.get("vpn").is_some_and(|m| m.data["n"] == 1))
        .await;
    assert!(p.list[0].placed && !p.list[0].look);
    assert_eq!(h.fake.starts("status"), 1);
    h.bus.publish(Event::Client(ClientMsg::Plugin {
        op: PluginOp::Send,
        name: "vpn".into(),
        row: None,
        slot: None,
        text: Some(r#"{"open":"/"}"#.into()),
        id: None,
        argv: vec![],
    }));
    timeout(Duration::from_secs(2), async {
        while h.fake.starts("status") < 2 {
            spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
        }
    })
    .await
    .expect("a message runs it again before its interval");
}

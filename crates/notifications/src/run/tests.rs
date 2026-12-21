//! Loop tests over a peer-to-peer D-Bus connection (no bus daemon).

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::Notif;
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::stream::StreamExt;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::time::timeout;
use zbus::{Variant, connection, proxy};

use super::*;
use crate::policy::rules;
use crate::store::{self, RuleAction};

#[proxy(
    interface = "org.freedesktop.Notifications",
    default_service = "org.freedesktop.Notifications",
    default_path = "/org/freedesktop/Notifications"
)]
trait Notifications {
    #[allow(clippy::too_many_arguments)]
    fn notify(
        &self,
        app_name: &str,
        replaces_id: u32,
        app_icon: &str,
        summary: &str,
        body: &str,
        actions: &[&str],
        hints: HashMap<&str, Variant<'_>>,
        expire_timeout: i32,
    ) -> zbus::Result<u32>;
    fn close_notification(&self, id: u32) -> zbus::Result<()>;
    fn get_capabilities(&self) -> zbus::Result<Vec<String>>;
    fn get_server_information(&self) -> zbus::Result<(String, String, String, String)>;
    #[zbus(signal)]
    fn notification_closed(&self, id: u32, reason: u32) -> zbus::Result<()>;
    #[zbus(signal)]
    fn action_invoked(&self, id: u32, action_key: String) -> zbus::Result<()>;
    #[zbus(signal)]
    fn activation_token(&self, id: u32, activation_token: String) -> zbus::Result<()>;
    #[zbus(signal)]
    fn notification_replied(&self, id: u32, text: String) -> zbus::Result<()>;
}

const WAIT: Duration = Duration::from_secs(3);

struct Harness {
    bus: Bus,
    rx: Receiver<Event>,
    proxy: NotificationsProxy<'static>,
    _conn: zbus::Connection,
    task: spectra_core::rt::JoinHandle<anyhow::Result<()>>,
}

/// The image cache sits next to the state file, inside the test's temp dir.
fn cache_of(state_path: &Path) -> PathBuf {
    state_path.with_file_name("notif-images")
}

async fn start(cfg: Config, state_path: PathBuf) -> Harness {
    let bus = Bus::new();
    let rx = bus.subscribe();
    let (a, b) = std::os::unix::net::UnixStream::pair().unwrap();
    let guid = zbus::Guid::generate();
    let (server, client) = spectra_core::rt::future::try_zip(
        connection::Builder::unix_stream(a)
            .server(guid)
            .p2p()
            .build(),
        connection::Builder::unix_stream(b).p2p().build(),
    )
    .await
    .unwrap();
    let srx = bus.subscribe();
    let cache = cache_of(&state_path);
    let task = spectra_core::rt::spawn(serve(server, bus.clone(), srx, cfg, state_path, cache));
    let proxy = NotificationsProxy::new(&client).await.unwrap();
    // Wait until the interface is registered. A call that arrives before
    // zbus runs the server side's object server gets no reply at all, so
    // each try has its own short timeout.
    timeout(WAIT, async {
        while !matches!(
            timeout(Duration::from_millis(100), proxy.get_server_information()).await,
            Ok(Ok(_))
        ) {
            spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
        }
    })
    .await
    .unwrap();
    Harness {
        bus,
        rx,
        proxy,
        _conn: client,
        task,
    }
}

fn enabled() -> Config {
    Config {
        enable: true,
        ..Config::default()
    }
}

fn tmp() -> (tempfile::TempDir, PathBuf) {
    let d = tempfile::tempdir().unwrap();
    let p = d.path().join("spectra").join("notifications.json");
    (d, p)
}

async fn notify(h: &Harness, summary: &str, actions: &[&str], expire: i32) -> u32 {
    h.proxy
        .notify(
            "app",
            0,
            "",
            summary,
            "body",
            actions,
            HashMap::new(),
            expire,
        )
        .await
        .unwrap()
}

async fn next_popups(rx: &mut Receiver<Event>) -> Vec<Notif> {
    timeout(WAIT, async {
        loop {
            if let Some(p) = rx.recv().await.unwrap().part::<Vec<Notif>>() {
                return p.clone();
            }
        }
    })
    .await
    .expect("PopupsChanged")
}

async fn next_history(rx: &mut Receiver<Event>) -> Vec<Notif> {
    timeout(WAIT, async {
        loop {
            if let Event::HistoryChanged(h) = rx.recv().await.unwrap() {
                return h.to_vec();
            }
        }
    })
    .await
    .expect("HistoryChanged")
}

fn read_saved(p: &Path) -> Option<Vec<Notif>> {
    Some(store::load(&std::fs::read_to_string(p).ok()?).items)
}

#[spectra_core::rt::test]
async fn p2p_capabilities() {
    let (_d, p) = tmp();
    let h = start(enabled(), p).await;
    assert_eq!(
        h.proxy.get_capabilities().await.unwrap(),
        vec![
            "actions",
            "body",
            "icon-static",
            "persistence",
            "inline-reply"
        ]
    );
    let info = h.proxy.get_server_information().await.unwrap();
    assert_eq!(
        info,
        (
            "spectra".into(),
            "spectra".into(),
            "0.1.0".into(),
            "1.2".into()
        )
    );
}

#[spectra_core::rt::test]
async fn p2p_notify_publishes_popup() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut hints = HashMap::new();
    hints.insert("urgency", Variant::U8(2));
    hints.insert("image-path", Variant::from("/i.png"));
    let id = h
        .proxy
        .notify(
            "app",
            0,
            "icon",
            "hello",
            "world",
            &["default", "Open"],
            hints,
            0,
        )
        .await
        .unwrap();
    assert_eq!(id, 1);
    let popups = next_popups(&mut h.rx).await;
    assert_eq!(popups.len(), 1);
    let n = &popups[0];
    assert_eq!(
        (n.id, n.summary.as_str(), n.body.as_str()),
        (1, "hello", "world")
    );
    assert_eq!(n.urgency, spectra_core::model::Urgency::Critical);
    assert_eq!(n.image.as_deref(), Some("/i.png"));
    assert_eq!(n.actions[0].key, "default");
    let hist = next_history(&mut h.rx).await;
    assert_eq!(hist.len(), 1);
    assert_eq!(notify(&h, "second", &[], 0).await, 2);
}

#[spectra_core::rt::test]
async fn p2p_replace_keeps_id() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let id = notify(&h, "a", &[], 0).await;
    next_popups(&mut h.rx).await;
    let id2 = h
        .proxy
        .notify("app", id, "", "a2", "", &[], HashMap::new(), 0)
        .await
        .unwrap();
    assert_eq!(id2, id);
    let popups = next_popups(&mut h.rx).await;
    assert_eq!(popups.len(), 1);
    assert_eq!(popups[0].summary, "a2");
    let hist = next_history(&mut h.rx).await;
    assert_eq!(hist.len(), 1);
}

#[spectra_core::rt::test]
async fn app_close_emits_3_once() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    let id = notify(&h, "a", &[], 0).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    h.proxy.close_notification(id).await.unwrap();
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    let args = sig.args().unwrap();
    assert_eq!((args.id, args.reason), (id, 3));
    assert!(next_popups(&mut h.rx).await.is_empty());
    // Already closed: a second call is answered but signals nothing.
    h.proxy.close_notification(id).await.unwrap();
    let short = Duration::from_millis(300);
    assert!(timeout(short, closed.next()).await.is_err());
}

#[spectra_core::rt::test]
async fn dismiss_emits_closed_reason_2() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    let id = notify(&h, "a", &[], 0).await;
    next_popups(&mut h.rx).await;
    h.bus.publish(Event::Client(ClientMsg::Dismiss { id }));
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    let args = sig.args().unwrap();
    assert_eq!((args.id, args.reason), (id, 2));
    assert!(next_popups(&mut h.rx).await.is_empty());
}

#[spectra_core::rt::test]
async fn expiry_of_stored_sends_no_closed() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    notify(&h, "a", &[], 200).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    assert!(next_popups(&mut h.rx).await.is_empty());
    // Stored: it stays open, so the app hears nothing.
    assert!(
        timeout(Duration::from_millis(300), closed.next())
            .await
            .is_err()
    );
}

#[spectra_core::rt::test]
async fn sharing_hides_then_restores() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    let keep = notify(&h, "keep", &[], 0).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    h.bus.publish(private(true));
    assert!(next_popups(&mut h.rx).await.is_empty());
    // A short one arrives and expires while hidden: no popup shown.
    notify(&h, "short", &[], 200).await;
    // Stored, so its expiry sends no Closed.
    let wait = Duration::from_millis(500);
    assert!(timeout(wait, closed.next()).await.is_err());
    h.bus.publish(private(false));
    let back = next_popups(&mut h.rx).await;
    assert_eq!(back.iter().map(|n| n.id).collect::<Vec<_>>(), vec![keep]);
}

#[spectra_core::rt::test]
async fn raw_share_hides_immediately() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    notify(&h, "a", &[], 0).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    h.bus.publish(private(true));
    assert!(next_popups(&mut h.rx).await.is_empty());
}

/// `privacy.notifications` as the modes resolve it.
fn private(on: bool) -> Event {
    Event::Settings {
        feature: "privacy".into(),
        values: [("notifications".to_string(), on.into())].into(),
    }
}

#[spectra_core::rt::test]
async fn a_lagged_bus_hides_until_the_next_privacy_settings() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    notify(&h, "a", &[], 0).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    h.bus.publish(private(true));
    assert!(next_popups(&mut h.rx).await.is_empty());
    // Other features' settings say nothing about privacy.
    h.bus.publish(Event::Settings {
        feature: "idle".into(),
        values: Default::default(),
    });
    let short = Duration::from_millis(300);
    assert!(timeout(short, next_popups(&mut h.rx)).await.is_err());
    h.bus.publish(private(false));
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
}

/// Whether DND is published as `want` within `wait`.
async fn dnd_becomes(rx: &mut Receiver<Event>, want: bool, wait: Duration) -> bool {
    timeout(wait, async {
        loop {
            if let Some(i) = rx
                .recv()
                .await
                .unwrap()
                .part::<spectra_core::model::NotificationsInfo>()
                && i.dnd == want
            {
                return;
            }
        }
    })
    .await
    .is_ok()
}

/// A share holds DND; after it, DND is what the user had (127, you).
#[spectra_core::rt::test]
async fn a_held_dnd_returns_to_the_users_own() {
    let held = |on: bool| Event::settings("notifications", [("dnd", on.into())]);
    let short = Duration::from_millis(300);
    for before in [true, false] {
        let (_d, p) = tmp();
        let mut h = start(enabled(), p).await;
        if before {
            h.bus.publish(Event::Client(ClientMsg::Dnd {
                set: spectra_core::model::DndChange::On,
            }));
            assert!(dnd_becomes(&mut h.rx, true, WAIT).await);
        }
        h.bus.publish(held(true));
        if !before {
            assert!(
                dnd_becomes(&mut h.rx, true, WAIT).await,
                "on during the share"
            );
        }
        h.bus.publish(held(false));
        if before {
            assert!(!dnd_becomes(&mut h.rx, false, short).await, "stays on");
        } else {
            assert!(dnd_becomes(&mut h.rx, false, WAIT).await, "off again after");
        }
    }
}

#[spectra_core::rt::test]
async fn a_rule_sets_do_not_disturb() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    notify(&h, "a", &[], 0).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    h.bus.publish(Event::Action {
        kind: "notifications.dnd".into(),
        params: serde_json::json!({"set": "on"}),
        cause: vec!["r".into()],
    });
    assert!(next_popups(&mut h.rx).await.is_empty(), "quiet");
}

#[spectra_core::rt::test]
async fn invoke_with_action_signals() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut invoked = h.proxy.receive_action_invoked().await.unwrap();
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    let id = notify(&h, "a", &["open", "Open"], 0).await;
    next_popups(&mut h.rx).await;
    h.bus.publish(Event::Client(ClientMsg::Invoke {
        id,
        action: "open".into(),
    }));
    let sig = timeout(WAIT, invoked.next()).await.unwrap().unwrap();
    let args = sig.args().unwrap();
    assert_eq!((args.id, args.action_key.as_str()), (id, "open"));
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    assert_eq!(sig.args().unwrap().reason, 2);
}

#[spectra_core::rt::test]
async fn invoke_without_action_ignored() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut invoked = h.proxy.receive_action_invoked().await.unwrap();
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    let id = notify(&h, "a", &["open", "Open"], 0).await;
    next_popups(&mut h.rx).await;
    h.bus.publish(Event::Client(ClientMsg::Invoke {
        id,
        action: "nope".into(),
    }));
    h.bus.publish(Event::Client(ClientMsg::Invoke {
        id: 99,
        action: "open".into(),
    }));
    let short = Duration::from_millis(300);
    assert!(timeout(short, invoked.next()).await.is_err());
    assert!(timeout(short, closed.next()).await.is_err());
    // Connection still up, popup still there.
    assert!(h.proxy.get_capabilities().await.is_ok());
    h.bus.publish(private(true));
    assert!(next_popups(&mut h.rx).await.is_empty());
    h.bus.publish(private(false));
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
}

#[spectra_core::rt::test]
async fn clear_closes_all_and_empties_history() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    assert!(next_history(&mut h.rx).await.is_empty(), "loaded at start");
    let id = notify(&h, "a", &[], 0).await;
    assert_eq!(next_history(&mut h.rx).await.len(), 1);
    h.bus.publish(Event::Client(ClientMsg::Clear));
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    let args = sig.args().unwrap();
    assert_eq!((args.id, args.reason), (id, 2));
    assert!(next_history(&mut h.rx).await.is_empty());
}

#[spectra_core::rt::test]
async fn history_persisted_after_debounce() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p.clone()).await;
    notify(&h, "a", &[], 0).await;
    next_history(&mut h.rx).await;
    spectra_core::rt::time::sleep(Duration::from_millis(500)).await;
    assert!(read_saved(&p).is_none(), "written before the debounce");
    spectra_core::rt::time::sleep(Duration::from_millis(900)).await;
    let saved = read_saved(&p).expect("saved after debounce");
    assert_eq!(saved.len(), 1);
    assert_eq!(saved[0].summary, "a");

    // A restart loads it and continues the ids.
    let mut h2 = start(enabled(), p).await;
    assert_eq!(next_history(&mut h2.rx).await, saved);
    assert_eq!(notify(&h2, "b", &[], 0).await, 2);
}

/// A saved entry, as an older run wrote it.
fn saved_notif(id: u32, icon: &str, image: Option<&str>) -> Notif {
    Notif {
        id,
        app: "app".into(),
        summary: format!("n{id}"),
        body: String::new(),
        icon: icon.into(),
        image: image.map(str::to_string),
        urgency: spectra_core::model::Urgency::Normal,
        actions: vec![],
        time: 1,
        desktop_entry: None,
        origin: None,
        category: None,
        reply_placeholder: None,
    }
}

#[spectra_core::rt::test]
async fn restart_forgets_pictures_whose_files_are_gone() {
    let (d, p) = tmp();
    std::fs::create_dir_all(p.parent().unwrap()).unwrap();
    let here = d.path().join("here.png");
    std::fs::write(&here, b"png").unwrap();
    let gone = d.path().join("run/spectra/shots/pick-1-2.png");
    let items = vec![
        saved_notif(1, "", Some(&format!("file://{}", gone.display()))),
        saved_notif(2, &gone.to_string_lossy(), Some(&here.to_string_lossy())),
        saved_notif(3, "firefox", Some("firefox")),
    ];
    std::fs::write(&p, store::save(4, &items)).unwrap();
    let mut h = start(enabled(), p).await;
    let pics: Vec<_> = next_history(&mut h.rx)
        .await
        .into_iter()
        .map(|n| (n.icon, n.image))
        .collect();
    assert_eq!(
        pics,
        vec![
            (String::new(), None),
            (String::new(), Some(here.to_string_lossy().into_owned())),
            ("firefox".into(), Some("firefox".into())),
        ]
    );
}

#[spectra_core::rt::test]
async fn picture_removed_later_is_forgotten_on_the_next_change() {
    let (d, p) = tmp();
    let mut h = start(enabled(), p).await;
    next_history(&mut h.rx).await;
    let shot = d.path().join("pick-1-2.png");
    std::fs::write(&shot, b"png").unwrap();
    let path = shot.to_string_lossy().into_owned();
    let hints = HashMap::from([("image-path", Variant::from(path.as_str()))]);
    notify_hints(&h, "app", hints, 0).await;
    assert_eq!(next_history(&mut h.rx).await[0].image, Some(path));
    std::fs::remove_file(&shot).unwrap();
    notify(&h, "b", &[], 0).await;
    let hist = next_history(&mut h.rx).await;
    assert_eq!(hist.len(), 2);
    assert!(hist.iter().all(|n| n.image.is_none()));
}

#[spectra_core::rt::test]
async fn corrupt_file_starts_empty() {
    let (_d, p) = tmp();
    std::fs::create_dir_all(p.parent().unwrap()).unwrap();
    std::fs::write(&p, "{not json").unwrap();
    let mut h = start(enabled(), p.clone()).await;
    assert!(next_history(&mut h.rx).await.is_empty());
    assert_eq!(notify(&h, "a", &[], 0).await, 1);
    assert_eq!(next_history(&mut h.rx).await.len(), 1);
    spectra_core::rt::time::sleep(Duration::from_millis(1400)).await;
    assert_eq!(read_saved(&p).expect("overwritten").len(), 1);
    assert_eq!(
        std::fs::read_to_string(p.with_extension("json.corrupt")).unwrap(),
        "{not json"
    );
}

#[spectra_core::rt::test]
async fn corrupt_backup_overwrites_older() {
    let (_d, p) = tmp();
    std::fs::create_dir_all(p.parent().unwrap()).unwrap();
    let bak = p.with_extension("json.corrupt");
    std::fs::write(&bak, "old").unwrap();
    std::fs::write(&p, "{new bad").unwrap();
    let mut h = start(enabled(), p.clone()).await;
    assert!(next_history(&mut h.rx).await.is_empty());
    assert_eq!(std::fs::read_to_string(&bak).unwrap(), "{new bad");
}

#[spectra_core::rt::test]
async fn disabled_never_connects() {
    let (_d, p) = tmp();
    std::fs::create_dir_all(p.parent().unwrap()).unwrap();
    std::fs::write(&p, "[]").unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let cache = cache_of(&p);
    let task = spectra_core::rt::spawn(run(bus.clone(), Config::default(), p.clone(), cache));
    // Only the settings and DND are published, never history; DND
    // still switches. (Weak: history is published only after the name is
    // acquired, so an enabled run with no reachable bus looks the same.)
    assert!(matches!(
        timeout(WAIT, rx.recv()).await.unwrap(),
        Ok(e) if e.part::<spectra_core::model::NotificationsInfo>().is_some_and(|i| !i.dnd)
    ));
    bus.publish(Event::Client(ClientMsg::Dnd {
        set: spectra_core::model::DndChange::On,
    }));
    assert!(matches!(
        timeout(WAIT, rx.recv()).await.unwrap(),
        Ok(Event::Client(ClientMsg::Dnd { set: _ }))
    ));
    assert!(matches!(
        timeout(WAIT, rx.recv()).await.unwrap(),
        Ok(e) if e.part::<spectra_core::model::NotificationsInfo>().is_some_and(|i| i.dnd)
    ));
    assert!(dnd::path_beside(&p).exists());
    assert!(!p.with_file_name("notifications.json.corrupt").exists());
    task.abort();
    assert!(
        timeout(WAIT, task)
            .await
            .unwrap()
            .unwrap_err()
            .is_cancelled()
    );
}

/// Real-bus check of `run`, including the name-taken path. Runs only against
/// a private bus: `SPECTRA_TEST_BUS_ADDRESS` must be set and equal to
/// `DBUS_SESSION_BUS_ADDRESS` (e.g. from `dbus-daemon --session
/// --print-address --fork`), so the real session's name is never touched.
#[spectra_core::rt::test]
#[ignore]
async fn live_private_bus() {
    let Ok(addr) = std::env::var("SPECTRA_TEST_BUS_ADDRESS") else {
        return;
    };
    assert_eq!(std::env::var("DBUS_SESSION_BUS_ADDRESS").unwrap(), addr);
    let (_d, p) = tmp();
    let bus_a = Bus::new();
    let mut rx_a = bus_a.subscribe();
    let a = spectra_core::rt::spawn(run(bus_a.clone(), enabled(), p.clone(), cache_of(&p)));
    let client = zbus::Connection::session().await.unwrap();
    let proxy = NotificationsProxy::new(&client).await.unwrap();
    let id = timeout(WAIT, async {
        loop {
            if let Ok(id) = proxy
                .notify("live", 0, "", "hi", "", &[], HashMap::new(), 0)
                .await
            {
                return id;
            }
            spectra_core::rt::time::sleep(Duration::from_millis(20)).await;
        }
    })
    .await
    .unwrap();
    assert_eq!(id, 1);
    assert_eq!(next_popups(&mut rx_a).await.len(), 1);

    // A second server finds the name taken: it keeps running, idle.
    let (_d2, p2) = tmp();
    let bus_b = Bus::new();
    let mut rx_b = bus_b.subscribe();
    let c2 = cache_of(&p2);
    let b = spectra_core::rt::spawn(run(bus_b.clone(), enabled(), p2, c2));
    spectra_core::rt::time::sleep(Duration::from_millis(500)).await;
    assert!(!b.is_finished());
    // Idle server publishes no (stale) history.
    // (It does publish its settings and DND.)
    while let Ok(ev) = rx_b.try_recv() {
        assert!(!matches!(ev, Event::HistoryChanged(_)), "{ev:?}");
    }
    // The first server still answers.
    assert_eq!(
        proxy
            .notify("live", 0, "", "again", "", &[], HashMap::new(), 0)
            .await
            .unwrap(),
        2
    );
    // Both hold a bus sender (DND publishes), so neither sees `Closed`;
    // the daemon aborts them on shutdown.
    drop(bus_b);
    b.abort();
    a.abort();
}

#[spectra_core::rt::test]
async fn abort_flushes_pending_save() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p.clone()).await;
    notify(&h, "a", &[], 0).await;
    next_history(&mut h.rx).await; // loaded
    next_history(&mut h.rx).await; // with "a"
    assert!(read_saved(&p).is_none(), "not yet saved");
    // Daemon shutdown aborts the module before the debounce fires.
    h.task.abort();
    assert!(h.task.await.unwrap_err().is_cancelled());
    let saved = read_saved(&p).expect("flushed on abort");
    assert_eq!(saved.len(), 1);
    assert_eq!(saved[0].summary, "a");
}

async fn notify_hints(
    h: &Harness,
    app: &str,
    hints: HashMap<&str, Variant<'_>>,
    expire: i32,
) -> u32 {
    h.proxy
        .notify(app, 0, "", "s", "", &["open", "Open"], hints, expire)
        .await
        .unwrap()
}

/// A 2x2 RGBA `image-data` hint.
fn image_hint() -> HashMap<&'static str, Variant<'static>> {
    let data: Vec<u8> = (0..16).map(|n| n * 10).collect();
    HashMap::from([(
        "image-data",
        Variant::from((2i32, 2i32, 8i32, true, 8i32, 4i32, data)),
    )])
}

#[spectra_core::rt::test]
async fn transient_expiry_sends_closed_1() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    let hints = HashMap::from([("transient", Variant::Bool(true))]);
    let id = notify_hints(&h, "app", hints, 200).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    let args = sig.args().unwrap();
    assert_eq!((args.id, args.reason), (id, 1));
}

#[spectra_core::rt::test]
async fn invoke_from_history_after_expiry() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut invoked = h.proxy.receive_action_invoked().await.unwrap();
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    let id = notify(&h, "a", &["open", "Open"], 200).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    assert!(next_popups(&mut h.rx).await.is_empty(), "expired");
    h.bus.publish(Event::Client(ClientMsg::Invoke {
        id,
        action: "open".into(),
    }));
    let sig = timeout(WAIT, invoked.next()).await.unwrap().unwrap();
    assert_eq!(sig.args().unwrap().id, id);
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    let args = sig.args().unwrap();
    assert_eq!((args.id, args.reason), (id, 2));
}

#[spectra_core::rt::test]
async fn delete_event_removes_and_signals() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    assert!(next_history(&mut h.rx).await.is_empty(), "loaded at start");
    let id = notify(&h, "a", &[], 0).await;
    assert_eq!(next_history(&mut h.rx).await.len(), 1);
    h.bus.publish(Event::Client(ClientMsg::Delete { id }));
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    let args = sig.args().unwrap();
    assert_eq!((args.id, args.reason), (id, 2));
    assert!(next_history(&mut h.rx).await.is_empty());
}

#[spectra_core::rt::test]
async fn ignore_rule_drops() {
    let (_d, p) = tmp();
    let cfg = Config {
        rules: vec![rules::Rule {
            app: Some("ignored-app".into()),
            desktop_entry: None,
            category: None,
            urgency: None,
            action: RuleAction::Ignore,
        }],
        ..enabled()
    };
    let mut h = start(cfg, p).await;
    assert!(next_history(&mut h.rx).await.is_empty(), "loaded at start");
    let id = notify_hints(&h, "ignored-app", HashMap::new(), 0).await;
    assert_eq!(id, 1);
    let short = Duration::from_millis(300);
    assert!(timeout(short, next_popups(&mut h.rx)).await.is_err());
    // The next one is shown and is the only entry anywhere.
    assert_eq!(notify(&h, "b", &[], 0).await, 2);
    let popups = next_popups(&mut h.rx).await;
    assert_eq!(popups.iter().map(|n| n.id).collect::<Vec<_>>(), vec![2]);
    let hist = next_history(&mut h.rx).await;
    assert_eq!(hist.iter().map(|n| n.id).collect::<Vec<_>>(), vec![2]);
}

#[spectra_core::rt::test]
async fn image_data_notification_gets_cached_path() {
    let (_d, p) = tmp();
    let cache = cache_of(&p);
    let mut h = start(enabled(), p).await;
    notify_hints(&h, "app", image_hint(), 0).await;
    let popups = next_popups(&mut h.rx).await;
    let img = PathBuf::from(popups[0].image.as_deref().expect("image path"));
    assert_eq!(img.parent(), Some(cache.as_path()));
    assert_eq!(img.extension().unwrap(), "png");
    assert!(img.is_file());
    let hist = next_history(&mut h.rx).await;
    assert_eq!(hist[0].image, popups[0].image);
}

#[spectra_core::rt::test]
async fn clear_prunes_image_on_save() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    notify_hints(&h, "app", image_hint(), 0).await;
    let popups = next_popups(&mut h.rx).await;
    let img = PathBuf::from(popups[0].image.clone().unwrap());
    assert!(img.is_file());
    h.bus.publish(Event::Client(ClientMsg::Clear));
    assert!(next_popups(&mut h.rx).await.is_empty());
    // Pruning waits for the debounced save.
    assert!(img.is_file());
    spectra_core::rt::time::sleep(Duration::from_millis(1400)).await;
    assert!(!img.exists(), "pruned on save");
}

#[spectra_core::rt::test]
async fn ignored_notification_persists_next_id() {
    let (_d, p) = tmp();
    let cfg = Config {
        rules: vec![rules::Rule {
            app: Some("ignored-app".into()),
            desktop_entry: None,
            category: None,
            urgency: None,
            action: RuleAction::Ignore,
        }],
        ..enabled()
    };
    let h = start(cfg, p.clone()).await;
    assert_eq!(notify_hints(&h, "ignored-app", HashMap::new(), 0).await, 1);
    let deadline = spectra_core::rt::time::Instant::now() + Duration::from_secs(5);
    loop {
        let next = std::fs::read_to_string(&p)
            .ok()
            .and_then(|s| serde_json::from_str::<serde_json::Value>(&s).ok())
            .map(|v| v["next_id"].clone());
        if next == Some(serde_json::json!(2)) {
            break;
        }
        assert!(
            spectra_core::rt::time::Instant::now() < deadline,
            "next_id not saved: {next:?}"
        );
        spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
    }
}

#[spectra_core::rt::test]
async fn saved_file_has_next_id() {
    let (_d, p) = tmp();
    let h = start(enabled(), p.clone()).await;
    notify(&h, "a", &[], 0).await;
    notify(&h, "b", &[], 0).await;
    spectra_core::rt::time::sleep(Duration::from_millis(1400)).await;
    let raw: serde_json::Value =
        serde_json::from_str(&std::fs::read_to_string(&p).expect("saved")).unwrap();
    assert_eq!(raw["next_id"], 3);
    assert_eq!(raw["items"].as_array().unwrap().len(), 2);
}

async fn next_info(rx: &mut Receiver<Event>) -> spectra_core::model::NotificationsInfo {
    timeout(WAIT, async {
        loop {
            if let Some(i) = rx
                .recv()
                .await
                .unwrap()
                .part::<spectra_core::model::NotificationsInfo>()
            {
                return i.clone();
            }
        }
    })
    .await
    .expect("NotificationsInfoChanged")
}

#[spectra_core::rt::test]
async fn info_carries_history_config() {
    use spectra_core::model::{HistoryInfo, HistoryLook, HistoryPlace};
    let (_d, p) = tmp();
    let history = HistoryInfo {
        look: HistoryLook::Timeline,
        place: HistoryPlace::Float,
        split_by_image: vec!["firefox".into()],
        no_split: vec![],
        keep_clicked: false,
        keep_dismissed: false,
        ..Default::default()
    };
    let cfg = Config {
        history: history.clone(),
        ..enabled()
    };
    let mut h = start(cfg, p).await;
    let info = next_info(&mut h.rx).await;
    assert_eq!(info.history, history);
    assert!(!info.dnd);
}

#[spectra_core::rt::test]
async fn dnd_hides_popups_stores_and_lets_critical_through() {
    use spectra_core::model::DndChange;
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    notify(&h, "before", &[], 0).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    h.bus
        .publish(Event::Client(ClientMsg::Dnd { set: DndChange::On }));
    assert!(next_info(&mut h.rx).await.dnd);
    // Turning it on clears the showing popup (stored, so no Closed).
    assert!(next_popups(&mut h.rx).await.is_empty());
    let quiet = notify(&h, "quiet", &[], 0).await;
    let hist = next_history(&mut h.rx).await;
    assert_eq!(hist[0].id, quiet);
    let critical = notify_hints(&h, "app", HashMap::from([("urgency", Variant::U8(2))]), 0).await;
    // The quiet one never showed: the next popups are the critical one alone.
    let popups = next_popups(&mut h.rx).await;
    assert_eq!(
        popups.iter().map(|n| n.id).collect::<Vec<_>>(),
        vec![critical]
    );
    assert!(
        timeout(Duration::from_millis(300), closed.next())
            .await
            .is_err()
    );
    h.bus.publish(Event::Client(ClientMsg::Dnd {
        set: DndChange::Toggle,
    }));
    assert!(!next_info(&mut h.rx).await.dnd);
}

#[spectra_core::rt::test]
async fn dnd_drops_never_stored_popups_with_expired() {
    use spectra_core::model::DndChange;
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    assert!(!next_info(&mut h.rx).await.dnd);
    h.bus
        .publish(Event::Client(ClientMsg::Dnd { set: DndChange::On }));
    assert!(next_info(&mut h.rx).await.dnd);
    let id = notify_hints(
        &h,
        "app",
        HashMap::from([("transient", Variant::Bool(true))]),
        0,
    )
    .await;
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    let args = sig.args().unwrap();
    assert_eq!((args.id, args.reason), (id, 1));
}

#[spectra_core::rt::test]
async fn dnd_survives_restart() {
    use spectra_core::model::DndChange;
    let (_d, p) = tmp();
    let mut h = start(enabled(), p.clone()).await;
    assert!(!next_info(&mut h.rx).await.dnd);
    h.bus
        .publish(Event::Client(ClientMsg::Dnd { set: DndChange::On }));
    assert!(next_info(&mut h.rx).await.dnd);
    h.task.abort();
    let _ = h.task.await;
    let mut h = start(enabled(), p).await;
    assert!(next_info(&mut h.rx).await.dnd);
}

mod activate;
mod reply;

#[spectra_core::rt::test]
async fn a_notice_with_actions_reports_the_press_once() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    h.bus.publish(Event::NoticeActions {
        summary: "vpn stopped".into(),
        body: "exit 1".into(),
        tag: "plugin:vpn".into(),
        actions: vec![("log".into(), "Open log".into())],
    });
    let popups = next_popups(&mut h.rx).await;
    let n = &popups[0];
    assert_eq!(
        (n.app.as_str(), n.actions[0].key.as_str()),
        ("Spectra", "log")
    );
    for _ in 0..2 {
        h.bus.publish(Event::Client(ClientMsg::Invoke {
            id: n.id,
            action: "log".into(),
        }));
    }
    let mut got = Vec::new();
    let _ = timeout(Duration::from_millis(500), async {
        loop {
            if let Ok(Event::NoticeInvoked { tag, action }) = h.rx.recv().await {
                got.push((tag, action));
            }
        }
    })
    .await;
    assert_eq!(got, [("plugin:vpn".to_string(), "log".to_string())]);
}

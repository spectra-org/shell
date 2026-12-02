//! A click on a notification: the default action after the
//! activation token, closed, out of history, and a focus request.

use spectra_core::model::{FocusHow, FocusRequest, HistoryInfo};
use zbus::MessageStream;
use zbus::message::Type;

use super::*;

async fn next_focus(rx: &mut Receiver<Event>) -> FocusRequest {
    timeout(WAIT, async {
        loop {
            if let Event::FocusApp(f) = rx.recv().await.unwrap() {
                return f;
            }
        }
    })
    .await
    .expect("FocusApp")
}

/// Waits for a `HistoryChanged` with `n` entries.
async fn history_len(rx: &mut Receiver<Event>, n: usize) {
    timeout(WAIT, async { while next_history(rx).await.len() != n {} })
        .await
        .expect("history length");
}

/// The member names of the next signals on `stream`, up to and including
/// `NotificationClosed`.
async fn signals_until_closed(stream: &mut MessageStream) -> Vec<(String, u32, String)> {
    let mut out = Vec::new();
    timeout(WAIT, async {
        while let Some(Ok(m)) = stream.next().await {
            if m.message_type() != Type::Signal {
                continue;
            }
            let h = m.header();
            let member = h.member().map(|s| s.to_string()).unwrap_or_default();
            let body = m.body();
            let (id, arg): (u32, String) = match member.as_str() {
                "NotificationClosed" => {
                    let (id, r): (u32, u32) = body.deserialize().unwrap();
                    (id, r.to_string())
                }
                _ => body.deserialize().unwrap(),
            };
            let done = member == "NotificationClosed";
            out.push((member, id, arg));
            if done {
                return;
            }
        }
    })
    .await
    .expect("signals");
    out
}

#[spectra_core::rt::test]
async fn click_invokes_default_after_token_and_removes() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut stream = MessageStream::from(&h._conn);
    let id = notify(&h, "Anna: hi", &["default", "View", "reply", "Reply"], 0).await;
    history_len(&mut h.rx, 1).await;
    h.bus.publish(Event::Client(ClientMsg::Activate {
        id,
        classes: vec!["teams-for-linux".into()],
        token: Some("tok-1".into()),
    }));
    assert_eq!(
        signals_until_closed(&mut stream).await,
        vec![
            ("ActivationToken".into(), id, "tok-1".into()),
            ("ActionInvoked".into(), id, "default".into()),
            ("NotificationClosed".into(), id, "2".into()),
        ]
    );
    assert_eq!(
        next_focus(&mut h.rx).await,
        FocusRequest {
            pid: None,
            classes: vec!["teams-for-linux".into()],
            how: FocusHow::Switch,
        }
    );
    history_len(&mut h.rx, 0).await;
}

#[spectra_core::rt::test]
async fn click_without_default_closes_and_focuses() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut stream = MessageStream::from(&h._conn);
    let id = notify(&h, "a", &["reply", "Reply"], 0).await;
    history_len(&mut h.rx, 1).await;
    h.bus.publish(Event::Client(ClientMsg::Activate {
        id,
        classes: vec!["signal".into()],
        token: None,
    }));
    assert_eq!(
        signals_until_closed(&mut stream).await,
        vec![("NotificationClosed".into(), id, "2".into())]
    );
    assert_eq!(next_focus(&mut h.rx).await.classes, vec!["signal"]);
    history_len(&mut h.rx, 0).await;
}

#[spectra_core::rt::test]
async fn keep_clicked_and_focus_none() {
    let (_d, p) = tmp();
    let cfg = Config {
        focus: FocusHow::None,
        history: HistoryInfo {
            keep_clicked: true,
            ..HistoryInfo::default()
        },
        ..enabled()
    };
    let mut h = start(cfg, p).await;
    let mut stream = MessageStream::from(&h._conn);
    let id = notify(&h, "a", &["default", "View"], 0).await;
    history_len(&mut h.rx, 1).await;
    h.bus.publish(Event::Client(ClientMsg::Activate {
        id,
        classes: vec!["x".into()],
        token: None,
    }));
    assert_eq!(
        signals_until_closed(&mut stream).await,
        vec![
            ("ActionInvoked".into(), id, "default".into()),
            ("NotificationClosed".into(), id, "2".into()),
        ]
    );
    // Still in history, without its actions now; no focus request.
    let hist = next_history(&mut h.rx).await;
    assert_eq!(hist.len(), 1);
    assert!(hist[0].actions.is_empty());
    let short = Duration::from_millis(300);
    assert!(timeout(short, next_focus(&mut h.rx)).await.is_err());
}

/// ×: out of history by default; `keep_dismissed` keeps it.
#[spectra_core::rt::test]
async fn dismiss_removes_unless_kept() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let id = notify(&h, "a", &[], 0).await;
    history_len(&mut h.rx, 1).await;
    h.bus.publish(Event::Client(ClientMsg::Dismiss { id }));
    history_len(&mut h.rx, 0).await;

    let (_d2, p2) = tmp();
    let cfg = Config {
        history: HistoryInfo {
            keep_dismissed: true,
            ..HistoryInfo::default()
        },
        ..enabled()
    };
    let mut h = start(cfg, p2).await;
    let id = notify(&h, "a", &[], 0).await;
    history_len(&mut h.rx, 1).await;
    h.bus.publish(Event::Client(ClientMsg::Dismiss { id }));
    assert!(next_popups(&mut h.rx).await.is_empty());
    let short = Duration::from_millis(300);
    assert!(timeout(short, history_len(&mut h.rx, 0)).await.is_err());
}

/// On a real (private) bus: the sender's pid reaches the focus request.
/// Run only under `env -u WAYLAND_DISPLAY -u DISPLAY -u
/// HYPRLAND_INSTANCE_SIGNATURE dbus-run-session` with
/// SPECTRA_PRIVATE_BUS=1, never on the session bus (it claims the name).
#[spectra_core::rt::test]
#[ignore]
async fn private_bus_click_carries_sender_pid() {
    if std::env::var("SPECTRA_PRIVATE_BUS").as_deref() != Ok("1") {
        panic!("set SPECTRA_PRIVATE_BUS=1 and run under dbus-run-session");
    }
    let (_d, p) = tmp();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let server = zbus::Connection::session().await.unwrap();
    let client = zbus::Connection::session().await.unwrap();
    let srx = bus.subscribe();
    let cache = cache_of(&p);
    let _task = spectra_core::rt::spawn(serve(server, bus.clone(), srx, enabled(), p, cache));
    let proxy = NotificationsProxy::new(&client).await.unwrap();
    timeout(WAIT, async {
        while proxy.get_server_information().await.is_err() {
            spectra_core::rt::time::sleep(Duration::from_millis(20)).await;
        }
    })
    .await
    .unwrap();
    let mut token = proxy.receive_activation_token().await.unwrap();
    let mut invoked = proxy.receive_action_invoked().await.unwrap();
    let mut closed = proxy.receive_notification_closed().await.unwrap();
    let id = proxy
        .notify(
            "Teams",
            0,
            "",
            "Anna",
            "hi",
            &["default", "View"],
            HashMap::new(),
            0,
        )
        .await
        .unwrap();
    history_len(&mut rx, 1).await;
    bus.publish(Event::Client(ClientMsg::Activate {
        id,
        classes: vec!["teams-for-linux".into()],
        token: Some("tok".into()),
    }));
    let t = timeout(WAIT, token.next()).await.unwrap().unwrap();
    assert_eq!(t.args().unwrap().activation_token, "tok");
    let i = timeout(WAIT, invoked.next()).await.unwrap().unwrap();
    assert_eq!(i.args().unwrap().action_key, "default");
    let c = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    assert_eq!(c.args().unwrap().reason, 2);
    let f = next_focus(&mut rx).await;
    assert_eq!(f.pid, Some(std::process::id()));
    history_len(&mut rx, 0).await;
}

/// A server on the private bus (SPECTRA_PRIVATE_BUS=1, dbus-run-session).
async fn private_bus(p: &Path) -> (Bus, Receiver<Event>, NotificationsProxy<'static>) {
    if std::env::var("SPECTRA_PRIVATE_BUS").as_deref() != Ok("1") {
        panic!("set SPECTRA_PRIVATE_BUS=1 and run under dbus-run-session");
    }
    let bus = Bus::new();
    let rx = bus.subscribe();
    let server = zbus::Connection::session().await.unwrap();
    let client = zbus::Connection::session().await.unwrap();
    let srx = bus.subscribe();
    let (path, cache) = (p.to_path_buf(), cache_of(p));
    drop(spectra_core::rt::spawn(serve(
        server,
        bus.clone(),
        srx,
        enabled(),
        path,
        cache,
    )));
    let proxy = NotificationsProxy::new(&client).await.unwrap();
    timeout(WAIT, async {
        while proxy.get_server_information().await.is_err() {
            spectra_core::rt::time::sleep(Duration::from_millis(20)).await;
        }
    })
    .await
    .unwrap();
    (bus, rx, proxy)
}

/// As `notify-send "No action" "Click me"`: no actions, default timeout.
async fn notify_send(proxy: &NotificationsProxy<'static>) -> u32 {
    let mut hints = HashMap::new();
    hints.insert("urgency", Variant::U8(1));
    hints.insert("sender-pid", Variant::I64(i64::from(std::process::id())));
    proxy
        .notify(
            "notify-send",
            0,
            "",
            "No action",
            "Click me",
            &[],
            hints,
            -1,
        )
        .await
        .unwrap()
}

/// Waits until the saved history file is empty.
async fn saved_empty(p: &Path) {
    timeout(WAIT, async {
        while read_saved(p).is_none_or(|h| !h.is_empty()) {
            spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
        }
    })
    .await
    .expect("saved history empty");
}

/// A click on a notification without actions: closed (reason 2), focus
/// asked for, out of history and the saved file, no ActionInvoked.
#[spectra_core::rt::test]
#[ignore]
async fn private_bus_click_without_actions_removes() {
    let (_d, p) = tmp();
    let (bus, mut rx, proxy) = private_bus(&p).await;
    let mut invoked = proxy.receive_action_invoked().await.unwrap();
    let mut closed = proxy.receive_notification_closed().await.unwrap();
    let id = notify_send(&proxy).await;
    history_len(&mut rx, 1).await;
    bus.publish(Event::Client(ClientMsg::Activate {
        id,
        classes: vec!["notify-send".into()],
        token: None,
    }));
    let c = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    assert_eq!((c.args().unwrap().id, c.args().unwrap().reason), (id, 2));
    assert_eq!(next_focus(&mut rx).await.pid, Some(std::process::id()));
    history_len(&mut rx, 0).await;
    let short = Duration::from_millis(300);
    assert!(timeout(short, invoked.next()).await.is_err());
    saved_empty(&p).await;
}

/// × on a popup (dismiss): closed (reason 2) and out of history.
#[spectra_core::rt::test]
#[ignore]
async fn private_bus_dismiss_removes() {
    let (_d, p) = tmp();
    let (bus, mut rx, proxy) = private_bus(&p).await;
    let mut closed = proxy.receive_notification_closed().await.unwrap();
    let id = notify_send(&proxy).await;
    history_len(&mut rx, 1).await;
    bus.publish(Event::Client(ClientMsg::Dismiss { id }));
    let c = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    assert_eq!((c.args().unwrap().id, c.args().unwrap().reason), (id, 2));
    history_len(&mut rx, 0).await;
    saved_empty(&p).await;
}

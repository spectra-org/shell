//! Inline reply: `NotificationReplied` with the text, then closed (2) and
//! out of history; a popup held while its field is open.

use super::*;

const REPLY: &[&str] = &["inline-reply", "Reply"];

fn reply(id: u32, text: &str) -> Event {
    Event::Client(ClientMsg::Reply {
        id,
        text: spectra_core::model::ReplyText::new(text),
    })
}

#[spectra_core::rt::test]
async fn a_reply_is_sent_then_the_notification_closes() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut replied = h.proxy.receive_notification_replied().await.unwrap();
    let mut closed = h.proxy.receive_notification_closed().await.unwrap();
    let id = notify(&h, "Mara", REPLY, 0).await;
    next_popups(&mut h.rx).await;
    h.bus.publish(reply(id, "Yes! Bring it"));
    let sig = timeout(WAIT, replied.next()).await.unwrap().unwrap();
    let args = sig.args().unwrap();
    assert_eq!((args.id, args.text.as_str()), (id, "Yes! Bring it"));
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    assert_eq!(
        (sig.args().unwrap().id, sig.args().unwrap().reason),
        (id, 2)
    );
    assert!(next_popups(&mut h.rx).await.is_empty());
    assert!(next_history(&mut h.rx).await.iter().all(|n| n.id != id));
}

#[spectra_core::rt::test]
async fn refused_without_inline_reply_with_empty_text_or_turned_off() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let mut replied = h.proxy.receive_notification_replied().await.unwrap();
    let plain = notify(&h, "a", &["open", "Open"], 0).await;
    let rep = notify(&h, "b", REPLY, 0).await;
    next_popups(&mut h.rx).await;
    h.bus.publish(reply(plain, "hi"));
    h.bus.publish(reply(rep, "  \n"));
    h.bus.publish(reply(99, "hi"));
    let short = Duration::from_millis(300);
    assert!(timeout(short, replied.next()).await.is_err());

    let (_d2, p2) = tmp();
    let off = Config {
        reply: false,
        ..enabled()
    };
    let h2 = start(off, p2).await;
    let caps = h2.proxy.get_capabilities().await.unwrap();
    assert!(!caps.iter().any(|c| c == "inline-reply"));
    let mut replied = h2.proxy.receive_notification_replied().await.unwrap();
    let id = notify(&h2, "b", REPLY, 0).await;
    h2.bus.publish(reply(id, "hi"));
    assert!(timeout(short, replied.next()).await.is_err());
}

#[spectra_core::rt::test]
async fn the_placeholder_and_the_setting_reach_the_shell() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    assert!(next_info(&mut h.rx).await.reply);
    let hints = HashMap::from([(
        "x-kde-reply-placeholder-text",
        Variant::from("Reply to Mara…"),
    )]);
    h.proxy
        .notify("kdeconnect", 0, "", "Mara", "hi", REPLY, hints, 0)
        .await
        .unwrap();
    let pop = next_popups(&mut h.rx).await;
    assert_eq!(pop[0].reply_placeholder.as_deref(), Some("Reply to Mara…"));
}

#[spectra_core::rt::test]
async fn a_held_popup_stays_until_let_go() {
    let (_d, p) = tmp();
    let mut h = start(enabled(), p).await;
    let id = notify(&h, "a", REPLY, 300).await;
    assert_eq!(next_popups(&mut h.rx).await.len(), 1);
    h.bus
        .publish(Event::Client(ClientMsg::PopupHold { id, on: true }));
    let held = timeout(Duration::from_millis(700), next_popups(&mut h.rx)).await;
    assert!(held.is_err(), "no change while held: {held:?}");
    h.bus
        .publish(Event::Client(ClientMsg::PopupHold { id, on: false }));
    assert!(next_popups(&mut h.rx).await.is_empty());
}

/// Real-bus check: a client sends a notification with `inline-reply`; the
/// reply reaches it as `NotificationReplied`, and no other client on the
/// bus sees the text. Private bus only, as `live_private_bus`.
#[spectra_core::rt::test]
#[ignore]
async fn live_private_bus_reply_goes_to_the_sender_alone() {
    let Ok(addr) = std::env::var("SPECTRA_TEST_BUS_ADDRESS") else {
        return;
    };
    assert_eq!(std::env::var("DBUS_SESSION_BUS_ADDRESS").unwrap(), addr);
    let (_d, p) = tmp();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let server = spectra_core::rt::spawn(run(bus.clone(), enabled(), p.clone(), cache_of(&p)));
    let client = zbus::Connection::session().await.unwrap();
    let proxy = NotificationsProxy::new(&client).await.unwrap();
    let other = zbus::Connection::session().await.unwrap();
    let other = NotificationsProxy::new(&other).await.unwrap();
    let mut overheard = other.receive_notification_replied().await.unwrap();
    let mut replied = proxy.receive_notification_replied().await.unwrap();
    let mut closed = proxy.receive_notification_closed().await.unwrap();
    let caps = timeout(WAIT, async {
        loop {
            if let Ok(c) = proxy.get_capabilities().await {
                return c;
            }
            spectra_core::rt::time::sleep(Duration::from_millis(20)).await;
        }
    })
    .await
    .unwrap();
    assert!(caps.iter().any(|c| c == "inline-reply"));
    let hints = HashMap::from([("x-kde-reply-placeholder-text", Variant::from("Reply…"))]);
    let id = proxy
        .notify("kdeconnect", 0, "", "Mara", "hi", REPLY, hints, 0)
        .await
        .unwrap();
    next_popups(&mut rx).await;
    bus.publish(reply(id, "on my way"));
    let sig = timeout(WAIT, replied.next()).await.unwrap().unwrap();
    assert_eq!(sig.args().unwrap().text, "on my way");
    let sig = timeout(WAIT, closed.next()).await.unwrap().unwrap();
    assert_eq!(sig.args().unwrap().reason, 2);
    let short = Duration::from_millis(300);
    assert!(timeout(short, overheard.next()).await.is_err());
    server.abort();
}

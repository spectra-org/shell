use super::*;
use spectra_core::model::{NotifAction, Urgency};

fn inc(summary: &str) -> Incoming {
    Incoming {
        app: "app".into(),
        replaces_id: 0,
        icon: String::new(),
        summary: summary.into(),
        body: String::new(),
        actions: vec![],
        urgency: Urgency::Normal,
        image: None,
        transient: false,
        desktop_entry: None,
        origin: None,
        category: None,
        image_data: None,
        expire_timeout: -1,
        pid: None,
        sender: None,
        reply_placeholder: None,
    }
}

fn with_action(summary: &str) -> Incoming {
    let mut i = inc(summary);
    i.actions = vec![NotifAction {
        key: "open".into(),
        label: "Open".into(),
    }];
    i
}

fn replacing(summary: &str, id: u32) -> Incoming {
    let mut i = inc(summary);
    i.replaces_id = id;
    i
}

fn store() -> Store {
    Store::new(5000, Saved::default())
}

/// Default rule, time zero.
fn add(s: &mut Store, i: Incoming) -> u32 {
    s.notify(i, RuleAction::Default, 0, 0)
}

#[test]
fn ids_increase() {
    let mut s = store();
    assert_eq!(add(&mut s, inc("a")), 1);
    assert_eq!(add(&mut s, inc("b")), 2);
    assert_eq!(add(&mut s, inc("c")), 3);
}

#[test]
fn replace_moves_to_front() {
    let mut s = store();
    let a = add(&mut s, inc("a"));
    add(&mut s, inc("b"));
    assert_eq!(
        s.notify(replacing("a2", a), RuleAction::Default, 3000, 20),
        a
    );
    assert_eq!(s.history().len(), 2);
    assert_eq!(s.history()[0].id, a);
    assert_eq!(s.history()[0].summary, "a2");
    assert_eq!(s.history()[0].time, 20);
    assert_eq!(s.popups(false).len(), 2);
    // Deadline restarted: 3000 + 5000.
    s.expire_due(5000);
    assert_eq!(s.popups(false).len(), 1);
    assert_eq!(s.popups(false)[0].id, a);
    assert_eq!(s.next_deadline(), Some(8000));
}

#[test]
fn replace_reshows_expired_popup() {
    let mut s = store();
    let a = add(&mut s, inc("a"));
    s.expire_due(5000);
    assert_eq!(
        s.notify(replacing("a2", a), RuleAction::Default, 6000, 0),
        a
    );
    assert_eq!(s.popups(false).len(), 1);
    assert_eq!(s.history().len(), 1);
}

#[test]
fn unknown_replace_is_new() {
    let mut s = store();
    assert_eq!(add(&mut s, replacing("x", 42)), 1);
    assert_eq!(s.history().len(), 1);
}

#[test]
fn default_timeout_applies() {
    let mut s = store();
    s.notify(inc("a"), RuleAction::Default, 100, 0);
    assert_eq!(s.next_deadline(), Some(5100));
    let mut b = inc("b");
    b.expire_timeout = 200;
    s.notify(b, RuleAction::Default, 100, 0);
    assert_eq!(s.next_deadline(), Some(300));
}

#[test]
fn zero_timeout_never_expires() {
    let mut s = store();
    let mut a = inc("a");
    a.expire_timeout = 0;
    add(&mut s, a);
    assert_eq!(s.next_deadline(), None);
    s.expire_due(u64::MAX);
    assert_eq!(s.popups(false).len(), 1);
}

#[test]
fn critical_default_never_expires() {
    let mut s = store();
    let mut a = inc("a");
    a.urgency = Urgency::Critical;
    add(&mut s, a);
    assert_eq!(s.next_deadline(), None);
    let mut b = inc("b");
    b.urgency = Urgency::Critical;
    b.expire_timeout = 200;
    add(&mut s, b);
    assert_eq!(s.next_deadline(), Some(200));
}

#[test]
fn expiry_stored_sends_nothing() {
    let mut s = store();
    add(&mut s, with_action("a"));
    s.expire_due(4999);
    assert_eq!(s.popups(false).len(), 1);
    s.expire_due(5000);
    assert!(s.popups(false).is_empty());
    assert_eq!(s.history().len(), 1);
    // Still open: the actions stay.
    assert_eq!(s.history()[0].actions.len(), 1);
    assert!(s.take_signals().is_empty());
}

#[test]
fn expiry_transient_sends_expired() {
    let mut s = store();
    let mut t = inc("t");
    t.transient = true;
    let id = add(&mut s, t);
    assert_eq!(s.popups(false).len(), 1);
    assert!(s.history().is_empty());
    s.expire_due(5000);
    assert_eq!(s.take_signals(), vec![(id, Reason::Expired)]);
    s.expire_due(6000);
    assert!(s.take_signals().is_empty());
}

#[test]
fn expiry_popup_only_sends_expired() {
    let mut s = store();
    let id = s.notify(inc("p"), RuleAction::PopupOnly, 0, 0);
    assert!(s.history().is_empty());
    s.expire_due(5000);
    assert_eq!(s.take_signals(), vec![(id, Reason::Expired)]);
}

#[test]
fn transient_replacement_leaves_history() {
    let mut s = store();
    let a = add(&mut s, inc("a"));
    let mut t = replacing("t", a);
    t.transient = true;
    add(&mut s, t);
    assert_eq!(s.history()[0].summary, "a");
    assert_eq!(s.popups(false)[0].summary, "t");
}

#[test]
fn invoke_after_expiry_works() {
    let mut s = store();
    let id = add(&mut s, with_action("a"));
    s.expire_due(5000);
    assert!(s.invoke(id, "open"));
    assert!(s.history().is_empty());
    assert_eq!(s.take_signals(), vec![(id, Reason::Dismissed)]);
    // Closed now: no second go.
    assert!(!s.invoke(id, "open"));
    assert!(s.take_signals().is_empty());
}

#[test]
fn invoke_unknown_key_false() {
    let mut s = store();
    let id = add(&mut s, with_action("a"));
    assert!(!s.invoke(id, "nope"));
    assert!(!s.invoke(99, "open"));
    assert!(s.take_signals().is_empty());
    assert_eq!(s.popups(false).len(), 1);
    assert_eq!(s.history()[0].actions.len(), 1);
}

fn with_default(summary: &str) -> Incoming {
    let mut i = inc(summary);
    i.actions = vec![NotifAction {
        key: "default".into(),
        label: "View".into(),
    }];
    i
}

#[test]
fn activate_default_removes_from_history() {
    let mut s = store();
    let id = add(&mut s, with_default("a"));
    assert!(s.activate(id, false));
    assert!(s.popups(false).is_empty());
    assert!(s.history().is_empty());
    assert_eq!(s.take_signals(), vec![(id, Reason::Dismissed)]);
    // Handled: a second click offers nothing and signals nothing.
    assert!(!s.activate(id, false));
    assert!(s.take_signals().is_empty());
}

#[test]
fn activate_without_default_still_handled() {
    let mut s = store();
    let id = add(&mut s, with_action("a"));
    assert!(!s.activate(id, false));
    assert!(s.popups(false).is_empty());
    assert!(s.history().is_empty());
    assert_eq!(s.take_signals(), vec![(id, Reason::Dismissed)]);
}

#[test]
fn activate_keep_clicked_stays_in_history() {
    let mut s = store();
    let id = add(&mut s, with_default("a"));
    assert!(s.activate(id, true));
    assert!(s.popups(false).is_empty());
    assert_eq!(s.history().len(), 1);
    assert!(s.history()[0].actions.is_empty());
    assert_eq!(s.take_signals(), vec![(id, Reason::Dismissed)]);
}

#[test]
fn activate_unknown_changes_nothing() {
    let mut s = store();
    add(&mut s, with_default("a"));
    assert!(!s.activate(99, false));
    assert!(s.take_signals().is_empty());
    assert_eq!(s.history().len(), 1);
}

#[test]
fn dismiss_then_clear_one_signal() {
    let mut s = store();
    let id = add(&mut s, inc("a"));
    s.dismiss(id);
    assert!(s.popups(false).is_empty());
    assert_eq!(s.history().len(), 1);
    s.clear();
    assert_eq!(s.take_signals(), vec![(id, Reason::Dismissed)]);
}

#[test]
fn app_close_reason_3_once() {
    let mut s = store();
    let id = add(&mut s, with_action("a"));
    s.app_close(id);
    s.app_close(id);
    assert_eq!(s.take_signals(), vec![(id, Reason::Closed)]);
    assert!(s.popups(false).is_empty());
    assert_eq!(s.history().len(), 1);
    assert!(s.history()[0].actions.is_empty());
}

#[test]
fn delete_removes_entry_and_signals_if_open() {
    let mut s = store();
    let id = add(&mut s, inc("a"));
    assert!(s.delete(id));
    assert!(s.history().is_empty());
    assert!(s.popups(false).is_empty());
    assert_eq!(s.take_signals(), vec![(id, Reason::Dismissed)]);
}

#[test]
fn delete_closed_entry_no_signal() {
    let mut s = store();
    let id = add(&mut s, inc("a"));
    s.dismiss(id);
    s.take_signals();
    assert!(s.delete(id));
    assert!(s.history().is_empty());
    assert!(s.take_signals().is_empty());
    assert!(!s.delete(id));
}

#[test]
fn keep_all_rekeys_old_entry() {
    let mut s = store();
    let a = s.notify(with_action("v1"), RuleAction::KeepAll, 0, 1);
    let r2 = s.notify(replacing("v2", a), RuleAction::KeepAll, 0, 2);
    let r3 = s.notify(replacing("v3", a), RuleAction::KeepAll, 0, 3);
    assert_eq!((r2, r3), (a, a));
    let h = s.history();
    assert_eq!(h.len(), 3);
    let mut ids: Vec<u32> = h.iter().map(|n| n.id).collect();
    assert_eq!(ids[0], a);
    ids.sort();
    ids.dedup();
    assert_eq!(ids.len(), 3);
    assert_eq!(
        h.iter().map(|n| n.summary.as_str()).collect::<Vec<_>>(),
        ["v3", "v2", "v1"]
    );
    // Only the newest is open; the old ones offer nothing.
    assert!(h[1..].iter().all(|n| n.actions.is_empty()));
    assert_eq!(s.popups(false).len(), 1);
    assert_eq!(s.popups(false)[0].id, a);
    assert!(s.take_signals().is_empty());
    s.dismiss(a);
    assert_eq!(s.take_signals(), vec![(a, Reason::Dismissed)]);
}

#[test]
fn ignore_returns_id_changes_nothing() {
    let mut s = store();
    let a = add(&mut s, inc("a"));
    let r = s.notify(replacing("x", a), RuleAction::Ignore, 1000, 9);
    assert_eq!(r, a);
    assert_eq!(s.history().len(), 1);
    assert_eq!(s.history()[0].summary, "a");
    assert_eq!(s.popups(false)[0].summary, "a");
    assert_eq!(s.next_deadline(), Some(5000));
    // A fresh one gets an id but nothing is stored.
    let b = s.notify(inc("b"), RuleAction::Ignore, 0, 0);
    assert_eq!(b, 2);
    assert_eq!(s.history().len(), 1);
    assert_eq!(s.popups(false).len(), 1);
    assert!(s.take_signals().is_empty());
}

#[test]
fn cap_drop_open_sends_expired() {
    let mut s = store();
    let mut n0 = with_action("n0");
    n0.expire_timeout = 0;
    let first = add(&mut s, n0);
    for i in 1..HISTORY_CAP {
        add(&mut s, inc(&format!("n{i}")));
    }
    assert!(s.take_signals().is_empty());
    add(&mut s, inc("over"));
    assert_eq!(s.history().len(), HISTORY_CAP);
    assert_eq!(s.take_signals(), vec![(first, Reason::Expired)]);
    // Its never-expiring popup goes with it.
    assert!(s.popups(false).iter().all(|p| p.id != first));
}

#[test]
fn history_cap_500() {
    let mut s = store();
    for i in 0..505 {
        add(&mut s, inc(&format!("n{i}")));
    }
    assert_eq!(s.history().len(), 500);
    assert_eq!(s.history()[0].id, 505);
    assert_eq!(s.history()[499].id, 6);
}

#[test]
fn popups_newest_first() {
    let mut s = store();
    add(&mut s, inc("a"));
    add(&mut s, inc("b"));
    let ids: Vec<u32> = s.popups(false).iter().map(|n| n.id).collect();
    assert_eq!(ids, vec![2, 1]);
}

#[test]
fn quiet_expires_all_but_critical() {
    let mut s = store();
    let normal = add(&mut s, inc("normal"));
    let mut c = inc("critical");
    c.urgency = Urgency::Critical;
    let critical = add(&mut s, c);
    let mut t = inc("transient");
    t.transient = true;
    let transient = add(&mut s, t);
    s.quiet();
    let ids: Vec<u32> = s.popups(false).iter().map(|n| n.id).collect();
    assert_eq!(ids, vec![critical]);
    // Stored ones stay in history and open; a never-stored one is gone.
    assert_eq!(s.history().len(), 2);
    assert!(s.history().iter().any(|n| n.id == normal));
    assert_eq!(s.take_signals(), vec![(transient, Reason::Expired)]);
}

#[test]
fn sharing_hides_popups() {
    let mut s = store();
    add(&mut s, inc("a"));
    assert!(s.popups(true).is_empty());
    assert_eq!(s.popups(false).len(), 1);
    // Timers keep running while hidden.
    s.expire_due(5000);
    assert!(s.popups(false).is_empty());
}

#[test]
fn clear_empties_both_and_signals_open() {
    let mut s = store();
    let a = add(&mut s, inc("a"));
    let b = add(&mut s, inc("b"));
    let c = add(&mut s, inc("c"));
    s.dismiss(c);
    s.take_signals();
    s.clear();
    let mut got = s.take_signals();
    got.sort_by_key(|(id, _)| *id);
    assert_eq!(got, vec![(a, Reason::Dismissed), (b, Reason::Dismissed)]);
    assert!(s.popups(false).is_empty());
    assert!(s.history().is_empty());
    assert_eq!(s.next_deadline(), None);
}

#[test]
fn restored_have_no_actions() {
    let mut s = store();
    let id = add(&mut s, with_action("a"));
    let r = Store::new(5000, load(&save(s.next_id(), s.history())));
    assert!(r.history()[0].actions.is_empty());
    let mut r = r;
    assert!(!r.invoke(id, "open"));
    assert!(r.take_signals().is_empty());
}

#[test]
fn next_id_survives_clear() {
    let mut s = store();
    add(&mut s, inc("a"));
    let b = add(&mut s, inc("b"));
    s.clear();
    let mut r = Store::new(5000, load(&save(s.next_id(), s.history())));
    assert!(add(&mut r, inc("c")) > b);
}

#[test]
fn next_id_after_restored_history() {
    let mut s = store();
    add(&mut s, inc("a"));
    add(&mut s, inc("b"));
    let mut r = Store::new(5000, load(&save(s.next_id(), s.history())));
    assert_eq!(add(&mut r, inc("c")), 3);
    assert_eq!(add(&mut store(), inc("x")), 1);
}

#[test]
fn legacy_array_loads() {
    let mut s = store();
    add(&mut s, inc("a"));
    add(&mut s, inc("b"));
    let legacy = serde_json::to_string(s.history()).unwrap();
    let saved = load(&legacy);
    assert_eq!(saved.items, s.history());
    let mut r = Store::new(5000, saved);
    assert_eq!(add(&mut r, inc("c")), 3);
}

#[test]
fn bad_json_empty() {
    for bad in ["not json", "", "{\"a\":1}"] {
        let saved = load(bad);
        assert!(saved.items.is_empty());
        assert_eq!(saved.next_id, 0);
    }
}

#[test]
fn object_without_next_id_loads() {
    let mut s = store();
    add(&mut s, inc("a"));
    let json = serde_json::json!({ "items": s.history() }).to_string();
    let saved = load(&json);
    assert_eq!(saved.items.len(), 1);
    assert_eq!(saved.next_id, 0);
    assert_eq!(add(&mut Store::new(5000, saved), inc("b")), 2);
}

#[test]
fn save_load_roundtrip() {
    let mut s = store();
    let mut a = inc("a");
    a.image = Some("/x.png".into());
    s.notify(a, RuleAction::Default, 0, 7);
    s.notify(inc("b"), RuleAction::Default, 0, 8);
    let saved = load(&save(s.next_id(), s.history()));
    assert_eq!(saved.next_id, 3);
    assert_eq!(saved.items, s.history());
}

#[test]
fn forget_pictures_clears_only_gone_ones() {
    let mut s = store();
    let mut a = inc("a");
    a.image = Some("/gone.png".into());
    a.icon = "/gone-icon.png".into();
    let mut b = inc("b");
    b.image = Some("/here.png".into());
    b.icon = "firefox".into();
    add(&mut s, a);
    add(&mut s, b);
    s.forget_pictures(|p| p.starts_with("/gone"));
    let pics: Vec<_> = s
        .history()
        .iter()
        .map(|n| (&*n.icon, n.image.as_deref()))
        .collect();
    assert_eq!(pics, vec![("firefox", Some("/here.png")), ("", None)]);
}

#[test]
fn rule_action_parses_snake_case() {
    let a: RuleAction = serde_json::from_str("\"popup_only\"").unwrap();
    assert_eq!(a, RuleAction::PopupOnly);
    assert_eq!(RuleAction::default(), RuleAction::Default);
}

mod hold;

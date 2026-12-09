//! A popup held on screen while its reply field is open.

use super::*;

#[test]
fn a_held_popup_does_not_expire() {
    let mut s = store();
    let id = add(&mut s, inc("a"));
    assert!(s.hold(id, true, 1000));
    assert_eq!(s.next_deadline(), None);
    s.expire_due(u64::MAX);
    assert_eq!(s.popups(false).len(), 1);
}

#[test]
fn let_go_it_gets_its_whole_timeout_again() {
    let mut s = store();
    let id = add(&mut s, inc("a"));
    s.hold(id, true, 1000);
    assert!(s.hold(id, false, 9000));
    assert_eq!(s.next_deadline(), Some(14000));
}

#[test]
fn one_that_never_expires_stays_so() {
    let mut s = store();
    let mut i = inc("a");
    i.expire_timeout = 0;
    let id = add(&mut s, i);
    s.hold(id, true, 0);
    s.hold(id, false, 10);
    assert_eq!(s.next_deadline(), None);
}

#[test]
fn an_app_timeout_comes_back() {
    let mut s = store();
    let mut i = inc("a");
    i.expire_timeout = 2000;
    let id = add(&mut s, i);
    s.hold(id, true, 500);
    s.hold(id, false, 3000);
    assert_eq!(s.next_deadline(), Some(5000));
}

#[test]
fn unknown_ids_change_nothing() {
    let mut s = store();
    add(&mut s, inc("a"));
    assert!(!s.hold(99, true, 0));
    assert_eq!(s.next_deadline(), Some(5000));
}

#[test]
fn the_placeholder_reaches_the_popup_and_history() {
    let mut s = store();
    let mut i = inc("a");
    i.reply_placeholder = Some("Reply to Mara…".into());
    add(&mut s, i);
    assert_eq!(
        s.popups(false)[0].reply_placeholder.as_deref(),
        Some("Reply to Mara…")
    );
    assert_eq!(
        s.history()[0].reply_placeholder.as_deref(),
        Some("Reply to Mara…")
    );
}

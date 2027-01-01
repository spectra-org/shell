//! The radios@1 node against the fake port, through a real router.

use std::sync::{Arc, Mutex};

use spectra_core::rt::sync::mpsc;
use spectra_router::Factory;

use super::{Calls, Fake, sw};
use crate::port::{Kind, Update};

fn fake(updates: Vec<Update>) -> (Factory, Arc<Mutex<Calls>>) {
    let calls = Arc::new(Mutex::new(Calls::default()));
    let c = calls.clone();
    let f: Factory = Arc::new(move |h| {
        let (feed, frx) = mpsc::unbounded_channel();
        for u in &updates {
            feed.send(u.clone()).unwrap();
        }
        // The feed stays open: a real watch never ends while rfkill is there.
        std::mem::forget(feed);
        let fake = Fake {
            rx: Mutex::new(Some(frx)),
            calls: c.clone(),
            pair_end: Arc::new(Mutex::new(None)),
            asks: Arc::new(Mutex::new(None)),
        };
        Box::pin(crate::node::run(h, Arc::new(fake)))
    });
    (f, calls)
}

#[spectra_core::rt::test]
async fn passes_the_radios_suite() {
    let (f, calls) = fake(vec![Update::Rfkill(Some(vec![
        sw(0, Kind::Wlan, true),
        sw(1, Kind::Bluetooth, false),
    ]))]);
    spectra_contracts_test::suite::check(&spectra_contracts::get("radios@1"), f)
        .await
        .unwrap();
    // The suite's sample `block` and `set_airplane` reach rfkill.
    assert_eq!(
        calls.lock().unwrap().blocks,
        [(Some(Kind::Wlan), false), (None, false)]
    );
}

#[spectra_core::rt::test]
async fn no_rfkill_is_a_valid_state_too() {
    let (f, calls) = fake(vec![Update::Rfkill(None)]);
    spectra_contracts_test::suite::check(&spectra_contracts::get("radios@1"), f)
        .await
        .unwrap();
    // Airplane mode is refused without rfkill: nothing to block.
    assert!(calls.lock().unwrap().blocks.iter().all(|b| b.0.is_some()));
}

#[test]
fn switches_become_the_state() {
    let s = crate::node::state(Some(&[sw(0, Kind::Wlan, true)]), false);
    assert!(s.rfkill && s.wifi.present && s.wifi.soft && !s.bluetooth.present);
    assert!(s.airplane, "every radio blocked");
    assert!(!crate::node::state(None, false).rfkill);
    // One radio back on during a flight: airplane mode stays, all on ends it.
    let half = [sw(0, Kind::Wlan, false), sw(1, Kind::Bluetooth, true)];
    assert!(crate::node::state(Some(&half), true).airplane);
    assert!(!crate::node::state(Some(&half), false).airplane);
    assert!(!crate::node::state(Some(&[sw(0, Kind::Wlan, false)]), true).airplane);
}

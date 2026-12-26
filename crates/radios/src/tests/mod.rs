//! The loop against a fake port.

use std::sync::{Arc, Mutex};
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{PairStep, RadiosInfo};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::BoxFuture;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::sync::mpsc::{self, UnboundedReceiver, UnboundedSender};

use crate::port::{Ask, Backend, Kind, Switch, Update};
use crate::{Config, run};

#[derive(Default)]
struct Calls {
    blocks: Vec<(Option<Kind>, bool)>,
    pairs: Vec<String>,
    answers: Vec<bool>,
    cancels: Vec<String>,
}

type PairEnd = Arc<Mutex<Option<spectra_core::rt::sync::oneshot::Receiver<Result<(), String>>>>>;

struct Fake {
    rx: Mutex<Option<UnboundedReceiver<Update>>>,
    calls: Arc<Mutex<Calls>>,
    /// The pairing's end, sent by the test.
    pair_end: PairEnd,
    asks: Arc<Mutex<Option<UnboundedSender<Update>>>>,
}

impl Backend for Fake {
    fn watch(&self, tx: UnboundedSender<Update>) -> BoxFuture<'static, ()> {
        let mut rx = self.rx.lock().unwrap().take().expect("one watch");
        Box::pin(async move {
            while let Some(u) = rx.recv().await {
                let _ = tx.send(u);
            }
        })
    }
    fn block(&self, kind: Option<Kind>, blocked: bool) -> BoxFuture<'static, anyhow::Result<()>> {
        self.calls.lock().unwrap().blocks.push((kind, blocked));
        Box::pin(async { Ok(()) })
    }
    fn pair(
        &self,
        device: String,
        tx: UnboundedSender<Update>,
    ) -> BoxFuture<'static, anyhow::Result<()>> {
        self.calls.lock().unwrap().pairs.push(device);
        *self.asks.lock().unwrap() = Some(tx);
        let end = self.pair_end.lock().unwrap().take().expect("an end");
        Box::pin(async move {
            match end.await {
                Ok(Ok(())) => Ok(()),
                Ok(Err(e)) => anyhow::bail!(e),
                Err(_) => anyhow::bail!("dropped"),
            }
        })
    }
    fn answer(&self, accept: bool) {
        self.calls.lock().unwrap().answers.push(accept);
    }
    fn cancel(&self, device: String) -> BoxFuture<'static, anyhow::Result<()>> {
        self.calls.lock().unwrap().cancels.push(device);
        Box::pin(async { Ok(()) })
    }
}

struct Run {
    bus: Bus,
    rx: Receiver<Event>,
    feed: UnboundedSender<Update>,
    calls: Arc<Mutex<Calls>>,
    pair_end: PairEnd,
    asks: Arc<Mutex<Option<UnboundedSender<Update>>>>,
}

fn start() -> Run {
    let bus = Bus::new();
    let rx = bus.subscribe();
    let (feed, frx) = mpsc::unbounded_channel();
    let calls = Arc::new(Mutex::new(Calls::default()));
    let pair_end = Arc::new(Mutex::new(None));
    let asks = Arc::new(Mutex::new(None));
    let fake = Fake {
        rx: Mutex::new(Some(frx)),
        calls: calls.clone(),
        pair_end: pair_end.clone(),
        asks: asks.clone(),
    };
    spectra_core::rt::spawn(run(bus.clone(), Config::default(), Arc::new(fake)));
    Run {
        bus,
        rx,
        feed,
        calls,
        pair_end,
        asks,
    }
}

async fn last(rx: &mut Receiver<Event>) -> Option<RadiosInfo> {
    let mut out = None;
    while let Ok(Ok(e)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        if let Some(i) = e.part::<RadiosInfo>() {
            out = Some(i.clone());
        }
    }
    out
}

fn sw(idx: u32, kind: Kind, soft: bool) -> Switch {
    Switch {
        idx,
        kind,
        soft,
        hard: false,
    }
}

fn client(r: &Run, m: ClientMsg) {
    r.bus.publish(Event::Client(m));
}

#[spectra_core::rt::test]
async fn airplane_follows_rfkill_and_stays_on_for_one_radio() {
    let mut r = start();
    r.feed
        .send(Update::Rfkill(Some(vec![
            sw(0, Kind::Wlan, false),
            sw(1, Kind::Bluetooth, false),
        ])))
        .unwrap();
    let i = last(&mut r.rx).await.unwrap();
    assert!(i.rfkill && i.wifi.present && i.bluetooth.present && !i.airplane);

    client(&r, ClientMsg::Airplane { on: None });
    let i = last(&mut r.rx).await.unwrap();
    assert!(i.airplane);
    assert_eq!(r.calls.lock().unwrap().blocks, [(None, true)]);
    r.feed
        .send(Update::Rfkill(Some(vec![
            sw(0, Kind::Wlan, true),
            sw(1, Kind::Bluetooth, true),
        ])))
        .unwrap();
    last(&mut r.rx).await;

    // Wi-Fi back on for the plane's network: airplane mode stays.
    client(
        &r,
        ClientMsg::RadioBlock {
            radio: "wifi".into(),
            blocked: false,
        },
    );
    r.feed
        .send(Update::Rfkill(Some(vec![
            sw(0, Kind::Wlan, false),
            sw(1, Kind::Bluetooth, true),
        ])))
        .unwrap();
    let i = last(&mut r.rx).await.unwrap();
    assert!(i.airplane && !i.wifi.soft && i.bluetooth.soft);
    assert_eq!(
        r.calls.lock().unwrap().blocks.last(),
        Some(&(Some(Kind::Wlan), false))
    );

    // Everything unblocked elsewhere (rfkill unblock all): off.
    r.feed
        .send(Update::Rfkill(Some(vec![
            sw(0, Kind::Wlan, false),
            sw(1, Kind::Bluetooth, false),
        ])))
        .unwrap();
    assert!(!last(&mut r.rx).await.unwrap().airplane);
}

#[spectra_core::rt::test]
async fn all_blocked_at_the_start_is_airplane_mode_and_no_rfkill_ignores_it() {
    let mut r = start();
    r.feed
        .send(Update::Rfkill(Some(vec![sw(0, Kind::Wlan, true)])))
        .unwrap();
    assert!(last(&mut r.rx).await.unwrap().airplane);
    r.feed.send(Update::Rfkill(None)).unwrap();
    let i = last(&mut r.rx).await.unwrap();
    assert!(!i.rfkill && !i.airplane);
    client(&r, ClientMsg::Airplane { on: Some(true) });
    assert_eq!(last(&mut r.rx).await, None);
    assert!(r.calls.lock().unwrap().blocks.is_empty());
}

const DEV: &str = "/org/bluez/hci0/dev_AA_BB";

#[spectra_core::rt::test]
async fn pairing_asks_then_ends() {
    let mut r = start();
    let (end, end_rx) = spectra_core::rt::sync::oneshot::channel();
    *r.pair_end.lock().unwrap() = Some(end_rx);
    client(&r, ClientMsg::BluetoothPair { device: DEV.into() });
    let p = last(&mut r.rx).await.unwrap().pairing.unwrap();
    assert_eq!(p.step, PairStep::Working);
    let asks = r.asks.lock().unwrap().clone().unwrap();
    asks.send(Update::Ask(Ask::Confirm {
        device: DEV.into(),
        passkey: 482915,
    }))
    .unwrap();
    let p = last(&mut r.rx).await.unwrap().pairing.unwrap();
    assert_eq!((p.step, p.passkey), (PairStep::Confirm, Some(482915)));
    // A second pairing waits for this one.
    client(
        &r,
        ClientMsg::BluetoothPair {
            device: "/org/bluez/hci0/dev_CC".into(),
        },
    );
    client(&r, ClientMsg::BluetoothPairReply { accept: true });
    last(&mut r.rx).await;
    assert_eq!(r.calls.lock().unwrap().answers, [true]);
    assert_eq!(r.calls.lock().unwrap().pairs, [DEV]);
    end.send(Ok(())).unwrap();
    assert_eq!(last(&mut r.rx).await.unwrap().pairing, None);
}

#[spectra_core::rt::test]
async fn declining_cancels_the_pairing() {
    let mut r = start();
    let (_end, end_rx) = spectra_core::rt::sync::oneshot::channel();
    *r.pair_end.lock().unwrap() = Some(end_rx);
    client(&r, ClientMsg::BluetoothPair { device: DEV.into() });
    last(&mut r.rx).await;
    client(&r, ClientMsg::BluetoothPairReply { accept: false });
    assert_eq!(last(&mut r.rx).await.unwrap().pairing, None);
    let c = r.calls.lock().unwrap();
    assert_eq!(
        (c.answers.as_slice(), c.cancels.as_slice()),
        (&[false][..], &[DEV.to_string()][..])
    );
}

#[spectra_core::rt::test(paused)]
async fn a_failure_shows_then_clears() {
    let mut r = start();
    let (end, end_rx) = spectra_core::rt::sync::oneshot::channel();
    *r.pair_end.lock().unwrap() = Some(end_rx);
    client(&r, ClientMsg::BluetoothPair { device: DEV.into() });
    last(&mut r.rx).await;
    end.send(Err("org.bluez.Error.AuthenticationFailed".into()))
        .unwrap();
    let p = last(&mut r.rx).await.unwrap().pairing.unwrap();
    assert_eq!(p.step, PairStep::Failed);
    assert_eq!(p.error.as_deref(), Some("AuthenticationFailed"));
    spectra_core::rt::time::advance(Duration::from_secs(7)).await;
    assert_eq!(last(&mut r.rx).await.unwrap().pairing, None);
}
mod node;

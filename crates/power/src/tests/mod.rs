//! The loop against a fake port.

mod item;
mod kinds;
mod node;
mod warn;

use std::sync::{Arc, Mutex};
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Charge, PowerInfo};
use spectra_core::rt::BoxFuture;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::sync::mpsc::{self, UnboundedReceiver, UnboundedSender};

use crate::port::{Action, Backend, Battery, Device, Profiles, Update};
use crate::run::apply;
use crate::{Config, run};

pub struct Fake {
    rx: Mutex<Option<UnboundedReceiver<Update>>>,
    pub sets: Arc<Mutex<Vec<String>>>,
    pub devices: Vec<Device>,
    pub acts: Arc<Mutex<Vec<Action>>>,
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

    fn set_profile(&self, profile: String) -> BoxFuture<'static, anyhow::Result<()>> {
        self.sets.lock().unwrap().push(profile);
        Box::pin(async { Ok(()) })
    }

    fn watch_devices(&self, tx: UnboundedSender<Vec<Device>>) -> BoxFuture<'static, ()> {
        let list = self.devices.clone();
        Box::pin(async move {
            let _ = tx.send(list);
            std::future::pending().await
        })
    }

    fn act(&self, action: Action) -> BoxFuture<'static, anyhow::Result<()>> {
        self.acts.lock().unwrap().push(action);
        Box::pin(async { Ok(()) })
    }
}

pub fn cfg(t: &str) -> Config {
    toml::from_str(t).unwrap()
}

pub struct Run {
    pub bus: Bus,
    pub rx: Receiver<Event>,
    pub feed: UnboundedSender<Update>,
    pub sets: Arc<Mutex<Vec<String>>>,
}

pub fn start(c: &str, first: bool) -> Run {
    let bus = Bus::new();
    let rx = bus.subscribe();
    let (feed, frx) = mpsc::unbounded_channel();
    let sets = Arc::new(Mutex::new(Vec::new()));
    let fake = Fake {
        rx: Mutex::new(Some(frx)),
        sets: sets.clone(),
        devices: Vec::new(),
        acts: Default::default(),
    };
    spectra_core::rt::spawn(run(bus.clone(), cfg(c), Arc::new(fake), first));
    Run {
        bus,
        rx,
        feed,
        sets,
    }
}

pub async fn next(rx: &mut Receiver<Event>) -> Option<Event> {
    spectra_core::rt::time::timeout(Duration::from_millis(200), rx.recv())
        .await
        .ok()?
        .ok()
}

/// Every event until the bus is quiet.
pub async fn drain(rx: &mut Receiver<Event>) -> Vec<Event> {
    let mut out = Vec::new();
    while let Some(e) = next(rx).await {
        out.push(e);
    }
    out
}

pub fn infos(evs: &[Event]) -> Vec<PowerInfo> {
    evs.iter()
        .filter_map(|e| e.part::<PowerInfo>().cloned())
        .collect()
}

pub fn notices(evs: &[Event]) -> Vec<String> {
    evs.iter()
        .filter_map(|e| match e {
            Event::Notice { summary, .. } => Some(summary.clone()),
            _ => None,
        })
        .collect()
}

pub fn discharging(percent: f64) -> Update {
    Update::Battery(Some(Battery {
        present: true,
        percent,
        charge: Charge::Discharging,
        on_battery: true,
        time_to_empty_s: 2280,
        time_to_full_s: 0,
        rate_w: 9.4,
    }))
}

pub fn charging(percent: f64) -> Update {
    Update::Battery(Some(Battery {
        present: true,
        percent,
        charge: Charge::Charging,
        on_battery: false,
        time_to_empty_s: 0,
        time_to_full_s: 3900,
        rate_w: 0.0,
    }))
}

pub fn profiles(active: &str) -> Update {
    Update::Profiles(Some(Profiles {
        active: active.into(),
        list: vec![
            "power-saver".into(),
            "balanced".into(),
            "performance".into(),
        ],
        degraded: None,
    }))
}

#[test]
fn apply_maps_the_reading() {
    let mut i = PowerInfo::default();
    apply(&mut i, discharging(79.6));
    assert!(i.present && i.upower && i.on_battery);
    assert_eq!((i.percent, i.time_left_s, i.rate_w), (80, 2280, Some(9.4)));
    apply(&mut i, charging(64.0));
    assert_eq!(
        (i.charge, i.time_left_s, i.rate_w),
        (Charge::Charging, 3900, None)
    );
    apply(&mut i, Update::Battery(None));
    assert!(!i.present && !i.upower);
    assert_eq!((i.low, i.critical), (15, 5));
}

#[test]
fn config_validates() {
    cfg("").validate().unwrap();
    for (t, want) in [
        ("low = 0", "power: low"),
        ("critical = 15", "power: critical"),
    ] {
        let e = cfg(t).validate().unwrap_err().to_string();
        assert!(e.starts_with(want), "{t}: {e}");
    }
    assert!(toml::from_str::<Config>("nope = 1").is_err());
}

#[spectra_core::rt::test]
async fn publishes_the_thresholds_then_the_readings() {
    let mut r = start("low = 20\ncritical = 8", true);
    let first = infos(&drain(&mut r.rx).await);
    assert_eq!(first.len(), 1);
    assert!(!first[0].present);
    assert_eq!((first[0].low, first[0].critical), (20, 8));
    r.feed.send(discharging(80.0)).unwrap();
    r.feed.send(profiles("balanced")).unwrap();
    let evs = drain(&mut r.rx).await;
    let changes: Vec<_> = evs
        .iter()
        .filter_map(|e| match e {
            Event::PowerChanged { before, now } => Some((before.is_some(), now.profile.clone())),
            _ => None,
        })
        .collect();
    assert_eq!(changes, [(false, String::new()), (true, "balanced".into())]);
    let last = infos(&evs).pop().unwrap();
    assert_eq!((last.percent, last.profiles.len()), (80, 3));
}

#[spectra_core::rt::test]
async fn disabled_stays_quiet() {
    let mut r = start("enable = false", true);
    r.feed.send(discharging(10.0)).unwrap();
    let evs = drain(&mut r.rx).await;
    assert_eq!(infos(&evs), [PowerInfo::default()]);
}

#[spectra_core::rt::test]
async fn a_rule_switches_the_profile_or_hears_why_not() {
    let mut r = start("", true);
    let act = |p: &str| Event::Action {
        kind: "power.profile".into(),
        params: serde_json::json!(p),
        cause: vec!["saver".into()],
    };
    r.bus.publish(act("power-saver"));
    let evs = drain(&mut r.rx).await;
    assert!(
        evs.iter()
            .any(|e| matches!(e, Event::ActionFailed { rule, error }
        if rule == "saver" && error.contains("no power-profiles-daemon")))
    );
    r.feed.send(profiles("balanced")).unwrap();
    drain(&mut r.rx).await;
    r.bus.publish(act("power-saver"));
    drain(&mut r.rx).await;
    assert_eq!(*r.sets.lock().unwrap(), ["power-saver"]);
}

#[spectra_core::rt::test]
async fn the_lid_changes_after_the_first_reading() {
    let mut r = start("", true);
    r.feed.send(Update::Lid(Some(true))).unwrap();
    let evs = drain(&mut r.rx).await;
    assert!(infos(&evs).last().unwrap().lid_closed);
    assert!(
        !evs.iter().any(|e| matches!(e, Event::LidChanged(_))),
        "not at the start"
    );
    r.feed.send(Update::Lid(Some(false))).unwrap();
    r.feed.send(Update::Lid(Some(true))).unwrap();
    let lids: Vec<bool> = drain(&mut r.rx)
        .await
        .iter()
        .filter_map(|e| match e {
            Event::LidChanged(c) => Some(*c),
            _ => None,
        })
        .collect();
    assert_eq!(lids, [false, true]);
}

#[spectra_core::rt::test]
async fn battery_mode_holds_on_the_battery_only() {
    let mut r = start("", true);
    r.feed.send(discharging(80.0)).unwrap();
    assert!(infos(&drain(&mut r.rx).await).last().unwrap().battery_mode);
    r.feed.send(charging(80.0)).unwrap();
    assert!(!infos(&drain(&mut r.rx).await).last().unwrap().battery_mode);
}

#[spectra_core::rt::test]
async fn battery_mode_can_be_off() {
    let mut r = start("[battery_mode]\nenable = false", true);
    r.feed.send(discharging(80.0)).unwrap();
    assert!(!infos(&drain(&mut r.rx).await).last().unwrap().battery_mode);
}

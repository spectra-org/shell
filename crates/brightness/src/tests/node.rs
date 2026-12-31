//! The brightness@1 node: the module's state through a real router, and its
//! commands as the module's bus events. No sysfs but a temp one, no real
//! ddcutil, brightnessctl or logind.

use std::sync::Arc;
use std::time::Duration;

use serde_json::{Value, json};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{BrightnessChange, BrightnessMap, KbdBacklight};
use spectra_router::{Conn, In, Manifest, Out, Registry, Router, Setup, patch};

fn contract() -> spectra_contracts::Entry {
    spectra_contracts::all()
        .into_iter()
        .find(|e| e.spec.id.to_string() == "brightness@1")
        .unwrap()
}

fn map(entries: &[(&str, u8)]) -> BrightnessMap {
    entries.iter().map(|(k, v)| (k.to_string(), *v)).collect()
}

async fn next(c: &Conn) -> Out {
    spectra_core::rt::time::timeout(Duration::from_secs(2), c.next())
        .await
        .expect("an answer in time")
        .expect("the router runs")
}

/// A router with the node and one consumer subscribed to it.
struct Rig {
    c: Conn,
    state: Value,
    id: u64,
}

impl Rig {
    async fn new(factory: spectra_router::Factory) -> Rig {
        let manifest = |t: &str| Manifest::parse(t, std::path::Path::new("/t")).unwrap();
        let nodes = [
            manifest("name = \"brightness\"\nprovides = [\"brightness@1\"]\nprocess = \"daemon\""),
            manifest("name = \"ui\"\nneeds = [\"brightness@1\"]\nprocess = \"qs\"\nalways = true"),
        ];
        let (router, hub) = Router::start(Setup {
            specs: spectra_contracts::specs(),
            registry: Registry {
                nodes: nodes.into_iter().map(|m| (m.name.clone(), m)).collect(),
                errors: vec![],
            },
            factories: [("brightness".to_string(), factory)].into(),
            config: json!({}),
        });
        spectra_core::rt::spawn(hub);
        let c = router.connect();
        c.send(In::Register { node: "ui".into() });
        c.send(In::Subscribe {
            node: Some("ui".into()),
            contract: contract().spec.id,
        });
        let mut rig = Rig {
            c,
            state: Value::Null,
            id: 0,
        };
        loop {
            if let Out::Snapshot { state, .. } = next(&rig.c).await {
                rig.state = state;
                return rig;
            }
        }
    }

    async fn until(&mut self, want: Value) {
        while self.state != want {
            match next(&self.c).await {
                Out::Patch { patch: p, .. } => patch::merge(&mut self.state, &p),
                Out::Snapshot { state, .. } => self.state = state,
                _ => {}
            }
        }
    }

    /// Sends a command; its error, if any.
    async fn command(&mut self, name: &str, args: Value) -> Option<String> {
        self.id += 1;
        self.c.send(In::Command {
            node: "ui".into(),
            contract: contract().spec.id,
            id: self.id,
            name: name.into(),
            args,
            args_held: false,
            to: None,
            timeout_ms: None,
        });
        loop {
            match next(&self.c).await {
                Out::Result { id, outcome } if id == self.id => return outcome.error,
                Out::Patch { patch: p, .. } => patch::merge(&mut self.state, &p),
                _ => {}
            }
        }
    }
}

fn state(monitors: &[(&str, u8)], level: u32, max: u32) -> Value {
    let m: Vec<Value> = monitors
        .iter()
        .map(|(n, p)| json!({"name": n, "percent": p}))
        .collect();
    json!({"monitors": m, "keyboard": {"level": level, "max": max}})
}

fn publish(bus: &Bus, monitors: &[(&str, u8)], level: u32, max: u32) {
    bus.publish(Event::slice(map(monitors)));
    bus.publish(Event::slice(KbdBacklight { level, max }));
}

/// The bus events a command made (not the state slices).
async fn asked(rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>) -> Vec<Event> {
    let mut out = Vec::new();
    while let Ok(Ok(ev)) =
        spectra_core::rt::time::timeout(Duration::from_millis(100), rx.recv()).await
    {
        if !matches!(ev, Event::Slice(_)) {
            out.push(ev);
        }
    }
    out
}

#[spectra_core::rt::test]
async fn passes_the_brightness_suite() {
    let bus = Bus::new();
    let factory = crate::node::factory(bus.clone());
    publish(&bus, &[("eDP-1", 50)], 1, 2);
    spectra_contracts::suite::check(&contract(), factory)
        .await
        .unwrap();
    // With nothing to control it is a valid provider too.
    spectra_contracts::suite::check(&contract(), crate::node::factory(Bus::new()))
        .await
        .unwrap();
}

#[spectra_core::rt::test]
async fn the_state_follows_the_module_also_from_before_the_node_started() {
    let bus = Bus::new();
    let factory = crate::node::factory(bus.clone());
    publish(&bus, &[("DP-1", 70)], 0, 0);
    spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
    let mut rig = Rig::new(factory).await;
    rig.until(state(&[("DP-1", 70)], 0, 0)).await;
    publish(&bus, &[("DP-1", 75), ("eDP-1", 40)], 1, 2);
    rig.until(state(&[("DP-1", 75), ("eDP-1", 40)], 1, 2)).await;
    // A removed monitor goes: the list is replaced whole.
    publish(&bus, &[("eDP-1", 40)], 1, 2);
    rig.until(state(&[("eDP-1", 40)], 1, 2)).await;
}

#[spectra_core::rt::test]
async fn commands_become_the_modules_events() {
    let bus = Bus::new();
    let factory = crate::node::factory(bus.clone());
    publish(&bus, &[("eDP-1", 50)], 1, 2);
    let mut rig = Rig::new(factory).await;
    rig.until(state(&[("eDP-1", 50)], 1, 2)).await;
    let mut rx = bus.subscribe();
    for (name, args) in [
        ("set", json!({"monitor": "eDP-1", "percent": 30})),
        ("step", json!({"monitor": null, "steps": -1})),
        ("key", json!({"focused": "DP-9", "steps": 1})),
        ("set_keyboard", json!({"level": 900})),
        ("step_keyboard", json!({"steps": -1})),
    ] {
        assert_eq!(rig.command(name, args).await, None, "{name}");
    }
    assert_eq!(
        asked(&mut rx).await,
        [
            Event::BrightnessSet {
                monitor: Some("eDP-1".into()),
                change: BrightnessChange::Value(30)
            },
            Event::BrightnessSet {
                monitor: None,
                change: BrightnessChange::Step(-1)
            },
            Event::BrightnessKey {
                focused: Some("DP-9".into()),
                step: 1
            },
            Event::KbdBrightnessSet(BrightnessChange::Value(255)),
            Event::KbdBrightnessSet(BrightnessChange::Step(-1)),
        ]
    );
}

#[spectra_core::rt::test]
async fn commands_with_nothing_to_control_answer_an_error() {
    let bus = Bus::new();
    let factory = crate::node::factory(bus.clone());
    let mut rig = Rig::new(factory).await;
    let mut rx = bus.subscribe();
    let none = Some("no controllable monitor".to_string());
    assert_eq!(
        rig.command("set", json!({"monitor": null, "percent": 30}))
            .await,
        none
    );
    assert_eq!(
        rig.command("key", json!({"focused": null, "steps": 1}))
            .await,
        none
    );
    assert_eq!(
        rig.command("step_keyboard", json!({"steps": 1}))
            .await
            .as_deref(),
        Some("no keyboard backlight")
    );
    publish(&bus, &[("eDP-1", 50)], 0, 0);
    rig.until(state(&[("eDP-1", 50)], 0, 0)).await;
    assert_eq!(
        rig.command("set", json!({"monitor": "DP-1", "percent": 30}))
            .await
            .as_deref(),
        Some("no controllable monitor DP-1")
    );
    assert_eq!(asked(&mut rx).await, []);
}

/// The whole path on a temp sysfs and a recording logind: a key and the
/// keyboard step through the router write the fake lights.
#[spectra_core::rt::test]
async fn commands_reach_the_lights() {
    let t = tempfile::tempdir().unwrap();
    for (class, dev, cur, max) in [
        ("backlight", "intel_backlight", "50", "100"),
        ("leds", "tpacpi::kbd_backlight", "1", "2"),
    ] {
        let d = t.path().join("class").join(class).join(dev);
        std::fs::create_dir_all(&d).unwrap();
        std::fs::write(d.join("brightness"), cur).unwrap();
        std::fs::write(d.join("max_brightness"), max).unwrap();
    }
    let sets: Arc<std::sync::Mutex<Vec<(String, u32)>>> = Arc::default();
    let s = sets.clone();
    let io = crate::Io {
        runner: Arc::new(|a| {
            assert_eq!(a[0], "ddcutil", "no brightnessctl");
            Box::pin(async { Err(std::io::Error::from(std::io::ErrorKind::NotFound)) })
        }),
        sysfs: Some(t.path().to_path_buf()),
        setter: Some(Arc::new(move |class, _, v| {
            s.lock().unwrap().push((class.to_string(), v));
            Box::pin(async { Ok(()) })
        })),
    };
    let bus = Bus::new();
    let factory = crate::node::factory(bus.clone());
    spectra_core::rt::spawn(crate::run_with(bus.clone(), Default::default(), io));
    bus.publish(Event::WindowsChanged(super::snap(&["eDP-1"])));
    bus.publish(Event::RolesChanged(Default::default()));
    let mut rig = Rig::new(factory).await;
    rig.until(state(&[("eDP-1", 50)], 1, 2)).await;
    rig.command("key", json!({"focused": "eDP-1", "steps": 1}))
        .await;
    rig.until(state(&[("eDP-1", 55)], 1, 2)).await;
    rig.command("step_keyboard", json!({"steps": 1})).await;
    rig.until(state(&[("eDP-1", 55)], 2, 2)).await;
    spectra_core::rt::time::sleep(Duration::from_millis(100)).await;
    assert_eq!(
        sets.lock().unwrap().as_slice(),
        [("backlight".to_string(), 55), ("leds".to_string(), 2)]
    );
}

//! Fakes for the ports: systemd, the session bus, /proc.

use std::collections::{BTreeMap, BTreeSet};
use std::sync::{Arc, Mutex};

use crate::checks::bus::{Keyring, SessionBus};
use crate::checks::procs::Procs;
use crate::checks::{Deps, extra};
use crate::units::{BoxFut, Units};

#[derive(Default)]
pub struct FakeUnits {
    pub active: Mutex<BTreeSet<String>>,
    pub started: Mutex<Vec<String>>,
    pub props: BTreeMap<(String, String), String>,
}

impl Units for FakeUnits {
    fn start<'a>(&'a self, unit: &'a str) -> BoxFut<'a, anyhow::Result<()>> {
        self.started.lock().unwrap().push(unit.into());
        self.active.lock().unwrap().insert(unit.into());
        Box::pin(async { Ok(()) })
    }
    fn is_active<'a>(&'a self, unit: &'a str) -> BoxFut<'a, bool> {
        let a = self.active.lock().unwrap().contains(unit);
        Box::pin(async move { a })
    }
    fn property<'a>(&'a self, unit: &'a str, prop: &'a str) -> BoxFut<'a, Option<String>> {
        let v = self.props.get(&(unit.into(), prop.into())).cloned();
        Box::pin(async move { v })
    }
}

#[derive(Default)]
pub struct FakeBus {
    pub owners: BTreeMap<String, u32>,
    pub activatable: BTreeSet<String>,
    pub keyring: Keyring,
}

impl SessionBus for FakeBus {
    fn owner_pid<'a>(&'a self, name: &'a str) -> BoxFut<'a, Option<u32>> {
        let p = self.owners.get(name).copied();
        Box::pin(async move { p })
    }
    fn activatable<'a>(&'a self, name: &'a str) -> BoxFut<'a, bool> {
        let a = self.activatable.contains(name);
        Box::pin(async move { a })
    }
    fn keyring(&self) -> BoxFut<'_, Keyring> {
        let l = self.keyring;
        Box::pin(async move { l })
    }
}

pub struct FakeProcs {
    pub pid: u32,
    pub names: BTreeMap<u32, String>,
    pub unit: Option<String>,
}

impl Default for FakeProcs {
    fn default() -> Self {
        FakeProcs {
            pid: 100,
            names: [(7, "gnome-keyring-d".to_string())].into(),
            unit: Some("spectra.service".into()),
        }
    }
}

impl Procs for FakeProcs {
    fn own_pid(&self) -> u32 {
        self.pid
    }
    fn name(&self, pid: u32) -> Option<String> {
        self.names.get(&pid).cloned()
    }
    fn names(&self) -> Vec<String> {
        self.names.values().cloned().collect()
    }
    fn own_unit(&self) -> Option<String> {
        self.unit.clone()
    }
}

/// A healthy session: Spectra owns notifications, an unlocked keyring,
/// the portals on demand, spectra.service part of the session.
pub fn healthy() -> (Arc<FakeUnits>, Deps) {
    let mut units = FakeUnits::default();
    units.props.insert(
        ("spectra.service".into(), "PartOf".into()),
        "graphical-session.target".into(),
    );
    let units = Arc::new(units);
    let bus = FakeBus {
        owners: [
            ("org.freedesktop.Notifications".to_string(), 100),
            ("org.freedesktop.secrets".to_string(), 7),
        ]
        .into(),
        activatable: [
            "org.freedesktop.portal.Desktop".to_string(),
            "org.freedesktop.impl.portal.desktop.hyprland".to_string(),
        ]
        .into(),
        keyring: Keyring::Unlocked,
    };
    let deps = Deps {
        bus: Arc::new(bus),
        units: units.clone(),
        procs: Arc::new(FakeProcs::default()),
    };
    (units, deps)
}

pub fn deps_with(bus: FakeBus, procs: FakeProcs) -> Deps {
    let (units, _) = healthy();
    Deps {
        bus: Arc::new(bus),
        units,
        procs: Arc::new(procs),
    }
}

pub const LIMIT: std::time::Duration = extra::TIMEOUT;

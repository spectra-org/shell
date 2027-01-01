//! The contracts (196), as data: one folder each with its Rust types
//! (`mod.rs`) and its fakes (`fakes/<scenario>.json`, their assets in
//! `fakes/icons/`). The tooling lives beside it: `spectra-contracts-gen`
//! (typed QML, QML fakes, docs), `spectra-contracts-check` (static QML checks)
//! and `spectra-contracts-test` (the provider suite, fake providers).

use serde_json::Value;
use spectra_router::{Contract, Spec};

pub mod audio;
pub mod bluetooth;
pub mod brightness;
pub mod fake;
pub mod indicator;
pub mod level;
pub mod modes;
pub mod network;
pub mod pairing;
pub mod power;
pub mod privacy;
pub mod radios;
pub mod tray;
pub mod workspaces;

/// One contract with what the generator and the fakes need.
pub struct Entry {
    pub spec: Spec,
    pub about: &'static str,
    /// The folder under `contracts/` and the base of the QML names.
    pub folder: &'static str,
    /// The QML type (`Network`; the provider is `NetworkProvider`).
    pub qml: &'static str,
    /// The state before anything is known (also the shape QML falls back to).
    pub empty: Value,
    pub fakes: Vec<fake::Scenario>,
}

impl Entry {
    /// Fake scenario `name`; panics if there is none (tests).
    pub fn fake(&self, name: &str) -> &fake::Scenario {
        self.fakes
            .iter()
            .find(|f| f.name == name)
            .unwrap_or_else(|| panic!("{}: no fake {name}", self.spec.id))
    }
}

fn entry<C: Contract>(folder: &'static str, qml: &'static str, fakes: &[(&str, &str)]) -> Entry {
    with_assets::<C>(folder, qml, fakes, &[])
}

/// `entry` for fakes that name files (`"asset:<file>"`, fake::Scenario::parse).
fn with_assets<C: Contract>(
    folder: &'static str,
    qml: &'static str,
    fakes: &[(&str, &str)],
    assets: &[(&str, &str)],
) -> Entry {
    Entry {
        spec: C::spec(),
        about: C::ABOUT,
        folder,
        qml,
        empty: serde_json::to_value(C::State::default()).expect("a state serializes"),
        fakes: fakes
            .iter()
            .map(|(name, json)| fake::Scenario::parse(name, json, assets).expect("a valid fake"))
            .collect(),
    }
}

/// Every contract, by name.
pub fn all() -> Vec<Entry> {
    vec![
        entry::<audio::Audio>("audio", "Audio", audio::FAKES),
        entry::<bluetooth::Bluetooth>("bluetooth", "Bluetooth", bluetooth::FAKES),
        entry::<brightness::Brightness>("brightness", "Brightness", brightness::FAKES),
        entry::<indicator::Indicator>("indicator", "Indicator", indicator::FAKES),
        entry::<level::Level>("level", "Level", level::FAKES),
        entry::<modes::Modes>("modes", "Modes", modes::FAKES),
        entry::<network::Network>("network", "Network", network::FAKES),
        entry::<pairing::Pairing>("pairing", "Pairing", pairing::FAKES),
        entry::<power::Power>("power", "Power", power::FAKES),
        entry::<privacy::Privacy>("privacy", "Privacy", privacy::FAKES),
        entry::<radios::Radios>("radios", "Radios", radios::FAKES),
        with_assets::<tray::Tray>("tray", "Tray", tray::FAKES, tray::FAKE_ASSETS),
        entry::<workspaces::Workspaces>("workspaces", "Workspaces", workspaces::FAKES),
    ]
}

/// The contract `id` (`power@1`); panics if there is none (tests).
pub fn get(id: &str) -> Entry {
    all()
        .into_iter()
        .find(|e| e.spec.id.to_string() == id)
        .unwrap_or_else(|| panic!("no contract {id}"))
}

/// The router's view of them.
pub fn specs() -> Vec<Spec> {
    all().into_iter().map(|e| e.spec).collect()
}

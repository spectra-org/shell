//! The contracts (196): one folder each with its Rust types (`mod.rs`),
//! its fakes (`fakes/<scenario>.json`) and its generated `schema.json`.
//! `codegen` writes the schema, the typed QML (`shell/contracts/`) and the docs
//! (`docs/contracts/`); `tests/generated.rs` keeps them in sync.

use serde_json::Value;
use spectra_router::{Contract, Spec};

pub mod audio;
pub mod bluetooth;
pub mod brightness;
pub mod codegen;
pub mod design;
pub mod fake;
pub mod indicator;
pub mod modes;
pub mod network;
pub mod overrides;
pub mod pairing;
pub mod power;
pub mod radios;
pub mod suite;
pub mod tray;
pub mod uses;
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

fn entry<C: Contract>(folder: &'static str, qml: &'static str, fakes: &[(&str, &str)]) -> Entry {
    Entry {
        spec: C::spec(),
        about: C::ABOUT,
        folder,
        qml,
        empty: serde_json::to_value(C::State::default()).expect("a state serializes"),
        fakes: fakes
            .iter()
            .map(|(name, json)| fake::Scenario::parse(name, json).expect("a valid fake"))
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
        entry::<modes::Modes>("modes", "Modes", modes::FAKES),
        entry::<network::Network>("network", "Network", network::FAKES),
        entry::<pairing::Pairing>("pairing", "Pairing", pairing::FAKES),
        entry::<power::Power>("power", "Power", power::FAKES),
        entry::<radios::Radios>("radios", "Radios", radios::FAKES),
        entry::<tray::Tray>("tray", "Tray", tray::FAKES),
        entry::<workspaces::Workspaces>("workspaces", "Workspaces", workspaces::FAKES),
    ]
}

/// The router's view of them.
pub fn specs() -> Vec<Spec> {
    all().into_iter().map(|e| e.spec).collect()
}

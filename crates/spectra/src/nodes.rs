//! The router (196) as the daemon runs it: the node dirs, the contracts
//! it knows and the nodes linked into this binary.

use std::collections::BTreeMap;
use std::future::Future;

use serde_json::Value;
use spectra_core::bus::Bus;
use spectra_router::{Factory, Registry, Router, Setup, Spec};

/// The contracts with a schema (the rest are only names in node.toml files).
pub fn specs() -> Vec<Spec> {
    spectra_contracts::specs()
}

/// The `process = "daemon"` nodes this binary links, by name.
pub fn factories(bus: &Bus) -> BTreeMap<String, Factory> {
    BTreeMap::from([
        (
            "modes".to_string(),
            spectra_rules::node::factory(bus.clone()),
        ),
        ("power".to_string(), spectra_power::node::factory()),
        (
            "pairing".to_string(),
            spectra_radios::pairing::node::factory(),
        ),
        ("radios".to_string(), spectra_radios::node::factory()),
        (
            "brightness".to_string(),
            spectra_brightness::node::factory(bus.clone()),
        ),
        (
            "weather".to_string(),
            spectra_weather::node::factory(bus.clone()),
        ),
    ])
}

/// `SPECTRA_NODES` (colon-separated dirs), then the package's
/// `share/spectra/nodes`.
pub fn registry() -> Registry {
    let exe = std::env::current_exe().ok();
    let dirs = spectra_router::manifest::dirs(std::env::var_os("SPECTRA_NODES"), exe.as_deref());
    let r = Registry::load(&dirs);
    for e in &r.errors {
        eprintln!("spectra: router: {e}");
    }
    r
}

/// config.toml as JSON for config@1; `{}` without one (or while it is broken).
pub fn config_json() -> Value {
    crate::config::path()
        .and_then(|p| std::fs::read_to_string(p).ok())
        .and_then(|t| spectra_router::config_json(&t).ok())
        .unwrap_or_else(|| Value::Object(Default::default()))
}

/// The router and its task.
pub fn router(bus: Bus) -> (Router, impl Future<Output = ()> + Send) {
    Router::start(Setup {
        specs: specs(),
        registry: registry(),
        factories: factories(&bus),
        config: config_json(),
    })
}

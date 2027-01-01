//! Router v2 (196): nodes register, publish contract state, subscribe and
//! send commands; the router keeps each contract's last state, routes
//! commands only to declared needs and runs the nodes' lifecycle.

pub mod check;
pub mod contract;
pub mod graph;
mod hub;
pub mod manifest;
pub mod node;
pub mod outbox;
pub mod patch;
pub mod plan;
pub mod views;
pub mod wire;

pub use contract::{Contract, ContractId, Kind, Spec};
pub use graph::Graph;
pub use hub::{Conn, Factory, NodeHandle, Router, Setup, Task};
pub use manifest::{Manifest, Process, Registry, Restart};
pub use node::{Mirror, mirror, parse_command};
pub use wire::{In, Out, Outcome};

/// config.toml (TOML) as the JSON config@1 carries.
pub fn config_json(text: &str) -> anyhow::Result<serde_json::Value> {
    let t: toml::Table = toml::from_str(text)?;
    Ok(serde_json::to_value(t)?)
}

/// `[router]` in config.toml.
#[derive(Clone, Debug, Default, serde::Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// The provider of each `single` contract, by node name, e.g.
    /// `{ "network@1" = "network" }`. Unset: the only one (or the first by
    /// name).
    pub providers: std::collections::BTreeMap<String, String>,
}

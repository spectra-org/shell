//! Plugins (184): one registry and health model for every tier, and tier
//! 1, command modules. Extension points for tiers 2 and 3: AGENTS.md.

pub mod adapters;
pub mod command;
pub mod config;
pub mod feature;
pub mod health;
pub mod log;
pub mod ports;
pub mod process;
pub mod qml;
pub mod registry;
pub mod run;

pub use config::{PluginEntry, Plugins};
pub use feature::PluginsFeature;

#[cfg(test)]
mod tests;

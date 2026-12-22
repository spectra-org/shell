//! Plugins (184): one kind of plugin, a program, a look or both; one
//! registry and health model. Extension points: AGENTS.md.

pub mod adapters;
pub mod command;
pub mod commands;
pub mod config;
pub mod feature;
pub mod health;
pub mod live;
pub mod load;
pub mod log;
pub mod manifest;
pub mod ports;
pub mod process;
pub mod program;
pub mod qml;
pub mod registry;
pub mod run;
pub mod settings;

pub use config::{PluginEntry, Plugins};
pub use feature::PluginsFeature;

#[cfg(test)]
mod tests;

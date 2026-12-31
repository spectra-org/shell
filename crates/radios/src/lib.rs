//! Radios module (166 AP1): airplane mode over rfkill as `state.radios`,
//! and two nodes: `radios@1` (rfkill, `node.rs`) and `pairing@1`
//! (Spectra's own BlueZ agent, `pairing/node.rs`). Networks and devices
//! are the shell's (Quickshell's Networking and Bluetooth).

mod bluez;
pub mod config;
pub mod feature;
pub mod node;
pub mod pairing;
pub mod port;
pub mod rfkill;
mod run;
mod system;

pub use config::Config;
pub use feature::RadiosFeature;
pub use run::run;

#[cfg(test)]
mod tests;

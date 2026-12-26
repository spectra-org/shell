//! Radios module (166 AP1, BT1): airplane mode over rfkill and Bluetooth
//! pairing through Spectra's own BlueZ agent, as `state.radios`. Networks
//! and devices are the shell's (Quickshell's Networking and Bluetooth).

mod bluez;
pub mod config;
pub mod feature;
pub mod node;
mod pairing;
pub mod port;
pub mod rfkill;
mod run;
mod system;

pub use config::Config;
pub use feature::RadiosFeature;
pub use run::run;

#[cfg(test)]
mod tests;

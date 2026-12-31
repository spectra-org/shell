//! Power module (166): the laptop battery from UPower and the power profile
//! from power-profiles-daemon, as `state.power`; warnings at `low` and
//! `critical`; the reactions' power kinds. Without UPower or a battery it
//! stays quiet.

pub mod config;
pub mod dbus;
pub mod feature;
mod kinds;
pub mod node;
pub mod port;
mod run;
mod warn;

pub use config::Config;
pub use feature::PowerFeature;
pub use run::run;

#[cfg(test)]
mod tests;

//! Fingerprints (171 FE1 + FH1; a Settings page since 178): enrolling and
//! removing fingers over fprintd on the system bus, asked by the shell's
//! Settings › Fingerprints, published as `state.fingerprint`. fprintd is
//! only asked while the page wants it (never at start); one claim at a
//! time, never while the lock is shown, released on stop, close, error,
//! lock and the daemon's exit.

pub mod feature;
pub use feature::FingerprintFeature;

mod dates;
pub mod session;

use serde::Deserialize;

/// `[fingerprint]`: Settings › Fingerprints, to add and remove fingers.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Settings › Fingerprints (its rail row), the global
    /// `spectra:fingerprints` and `spectra fingerprint`. fprintd is
    /// asked only while the page shows.
    pub enable: bool,
}

impl Default for Config {
    fn default() -> Self {
        Config { enable: true }
    }
}

#[cfg(test)]
mod tests;

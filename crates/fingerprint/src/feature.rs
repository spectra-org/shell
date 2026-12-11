//! Fingerprints (Settings › Fingerprints) as a daemon feature.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::FingerprintEnroll;

use crate::{Config, session};

pub struct FingerprintFeature(pub Config);

/// Where Spectra keeps when each finger was added (fprintd keeps no date).
pub const DATES_FILE: &str = "fingerprints.json";

impl Feature for FingerprintFeature {
    fn name(&self) -> &'static str {
        "fingerprint"
    }

    spectra_core::parts!(FingerprintEnroll);

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let dates = ctx.dirs.state(DATES_FILE)?;
        let rx = ctx.bus.subscribe();
        Ok(vec![Box::pin(session::run(
            ctx.bus.clone(),
            rx,
            self.0.enable,
            dates,
            zbus::Connection::system,
        ))])
    }
}

//! Airplane mode and Bluetooth pairing as a daemon feature.

use std::sync::Arc;

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::RadiosInfo;

use crate::{Config, run, system::System};

pub struct RadiosFeature(pub Config);

impl Feature for RadiosFeature {
    fn name(&self) -> &'static str {
        "radios"
    }

    spectra_core::parts!(RadiosInfo);

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(
            ctx.bus.clone(),
            self.0,
            Arc::new(System::default()),
        ))])
    }
}

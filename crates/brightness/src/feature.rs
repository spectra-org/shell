//! Monitor brightness as a daemon feature, on the system's tools.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::BrightnessMap;

use crate::{Config, run, system_runner};

pub struct BrightnessFeature(pub Config);

impl Feature for BrightnessFeature {
    fn name(&self) -> &'static str {
        "brightness"
    }

    spectra_core::parts!(BrightnessMap);

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(
            ctx.bus.clone(),
            self.0,
            system_runner(),
        ))])
    }
}

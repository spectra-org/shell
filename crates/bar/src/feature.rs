//! The bar as a daemon feature.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::{BarInfo, Camera};

use crate::{Config, camera, run};

pub struct BarFeature(pub Config);

impl Feature for BarFeature {
    fn name(&self) -> &'static str {
        "bar"
    }

    spectra_core::parts!(BarInfo, Camera);

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![
            Box::pin(camera::run(ctx.bus.clone(), self.0.clone())),
            Box::pin(run(ctx.bus.clone(), self.0)),
        ])
    }
}

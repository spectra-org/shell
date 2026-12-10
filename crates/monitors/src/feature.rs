//! Monitor roles as a daemon feature.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::LayoutsInfo;

use crate::{Config, run};

pub struct MonitorsFeature(pub Config);

impl Feature for MonitorsFeature {
    fn name(&self) -> &'static str {
        "monitors"
    }

    spectra_core::parts!(LayoutsInfo);

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let state = ctx.dirs.state("monitors.json")?;
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0, state))])
    }
}

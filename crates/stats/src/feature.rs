//! System stats as a daemon feature.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::Stats;

use crate::{Config, run};

pub struct StatsFeature(pub Config);

impl Feature for StatsFeature {
    fn name(&self) -> &'static str {
        "stats"
    }

    spectra_core::parts!(Option<Stats>);

    fn reactions(&self) -> spectra_core::reactions::Registry {
        spectra_core::reactions::Registry::new().setting(
            "stats.panel",
            "The stats panel samples and shows (the gaming preset holds it on)",
            false,
        )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0))])
    }
}

//! The big clock as a daemon feature.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::ClockInfo;
use spectra_core::reactions::Registry;

use crate::{Config, hidden_modes, run};

pub struct ClockFeature(pub Config);

impl Feature for ClockFeature {
    fn name(&self) -> &'static str {
        "clock"
    }

    spectra_core::parts!(ClockInfo);

    /// `[clock.modes]` (and `locked` unless set normal) as `clock.hidden`.
    fn reactions(&self) -> Registry {
        hidden_modes(&self.0).into_iter().fold(
            Registry::new().setting("clock.hidden", "The big clock is hidden", false),
            |r, m| r.mode_set(m, "clock.hidden", true, "config: clock.modes"),
        )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0))])
    }
}

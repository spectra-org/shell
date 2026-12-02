//! Idle handling as a daemon feature.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::IdleInfo;
use spectra_core::reactions::Registry;

use crate::{Config, run};

pub struct IdleFeature(pub Config);

impl Feature for IdleFeature {
    fn name(&self) -> &'static str {
        "idle"
    }

    spectra_core::parts!(IdleInfo);

    /// `idle.hold`; `except_modes` turns it on in those modes.
    fn reactions(&self) -> Registry {
        let r = Registry::new().setting(
            "idle.hold",
            "With `mode = \"context\"`: no idle actions",
            false,
        );
        self.0.except_modes.iter().fold(r, |r, m| {
            r.mode_set(m.clone(), "idle.hold", true, "config: idle.except_modes")
        })
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0))])
    }
}

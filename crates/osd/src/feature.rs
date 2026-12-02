//! The OSD as a daemon feature.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::OsdInfo;
use spectra_core::reactions::Registry;

use crate::{Config, run};

pub struct OsdFeature(pub Config);

impl Feature for OsdFeature {
    fn name(&self) -> &'static str {
        "osd"
    }

    spectra_core::parts!(OsdInfo);

    /// `[osd.modes]` as `osd.hidden` on those modes.
    fn reactions(&self) -> Registry {
        Registry::new()
            .setting("osd.hidden", "The OSD does not show", false)
            .hidden_in("osd.hidden", &self.0.modes, "config: osd.modes")
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0))])
    }
}

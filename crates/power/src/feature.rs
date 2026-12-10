//! The battery and power profiles as a daemon feature.

use std::sync::Arc;

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::PowerInfo;
use spectra_core::reactions::Registry;

use crate::{Config, dbus, run};

pub struct PowerFeature(pub Config);

impl Feature for PowerFeature {
    fn name(&self) -> &'static str {
        "power"
    }

    spectra_core::parts!(PowerInfo);

    fn reactions(&self) -> Registry {
        crate::kinds::registry()
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(
            ctx.bus.clone(),
            self.0,
            Arc::new(dbus::System),
            ctx.first,
        ))])
    }
}

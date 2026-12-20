//! Monitor roles and display settings as a daemon feature.

use std::sync::Arc;

use spectra_core::displays::DisplayBackend;
use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::{DisplaysInfo, LayoutsInfo};

use crate::displays::{self, Displays, FileStore};
use crate::{Config, run_with};

pub struct MonitorsFeature {
    pub cfg: Config,
    pub displays: displays::Config,
    /// The compositor's side of display settings; none: roles only.
    pub backend: Option<Arc<dyn DisplayBackend>>,
}

impl Feature for MonitorsFeature {
    fn name(&self) -> &'static str {
        "monitors"
    }

    spectra_core::parts!(LayoutsInfo, DisplaysInfo);

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let state = ctx.dirs.state("monitors.json")?;
        let displays = match self.backend {
            Some(b) => Some(Displays::new(
                self.displays,
                b,
                Box::new(FileStore(ctx.dirs.state("displays.json")?)),
            )),
            None => None,
        };
        Ok(vec![Box::pin(run_with(
            ctx.bus.clone(),
            self.cfg,
            state,
            displays,
        ))])
    }
}

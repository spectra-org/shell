//! Plugins as a daemon feature.

use std::collections::HashSet;
use std::sync::Arc;

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::{CustomModule, PluginsInfo};

use crate::adapters::shell::ShellSpawner;
use crate::config::Plugins;
use crate::run::{Setup, run};

pub struct PluginsFeature {
    /// `[[bar.custom]]`.
    pub custom: Vec<CustomModule>,
    /// `[plugins.<name>]`.
    pub plugins: Plugins,
    /// Every bar's entries (all monitors): what is placed.
    pub placed: HashSet<String>,
}

impl Feature for PluginsFeature {
    fn name(&self) -> &'static str {
        "plugins"
    }

    spectra_core::parts!(PluginsInfo);

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let log_dir = ctx.dirs.state("plugins")?;
        let copies = ctx.dirs.cache("plugin-copies")?;
        let spawner = ShellSpawner::default();
        let reaper = spawner.reaper();
        let run = run(
            ctx.bus.clone(),
            Setup {
                custom: self.custom,
                plugins: self.plugins,
                placed: self.placed,
                spawner: Arc::new(spawner),
                log_dir,
                copies,
            },
        );
        Ok(vec![Box::pin(async move {
            // Dropped with the loop: no plugin outlives the feature.
            let _reaper = reaper;
            run.await
        })])
    }
}

//! The launcher as a daemon feature; its counts live in `launcher.json`.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::reactions::Registry;

use crate::commands::power::PowerAction;
use crate::{Config, Deps, run};

pub struct LauncherFeature {
    pub cfg: Config,
    pub deps: Deps,
}

impl Feature for LauncherFeature {
    fn name(&self) -> &'static str {
        "launcher"
    }

    /// `launcher.power`: a power row's command from a rule.
    fn reactions(&self) -> Registry {
        Registry::new().action::<PowerAction>(
            "launcher.power",
            "Run a power row's command: \"suspend\", \"hibernate\", \"shutdown\", \"reboot\", \"firmware\" or \"lock\"",
        )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let state = ctx.dirs.state("launcher.json")?;
        Ok(vec![Box::pin(run(
            ctx.bus.clone(),
            self.cfg,
            state,
            self.deps,
        ))])
    }
}

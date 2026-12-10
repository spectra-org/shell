//! The welcome as a daemon feature.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::WelcomeInfo;

use crate::{Config, Setup, checks, run, store};

pub struct WelcomeFeature {
    pub cfg: Config,
    /// `[notifications] enable`: the notification check runs.
    pub notifications: bool,
}

impl Feature for WelcomeFeature {
    fn name(&self) -> &'static str {
        "welcome"
    }

    spectra_core::parts!(WelcomeInfo);

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let setup = Setup {
            cfg: self.cfg,
            cx: checks::Context {
                notifications: self.notifications,
                polkit: None,
            },
            deps: checks::Deps::real(),
            path: ctx.dirs.state(store::FILE)?,
            first: ctx.first,
            extra_limit: checks::extra::TIMEOUT,
        };
        Ok(vec![Box::pin(run(ctx.bus.clone(), setup))])
    }
}

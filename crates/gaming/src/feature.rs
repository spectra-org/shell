//! Game detection as a daemon feature; the marks live in `games.json`.

use spectra_core::bus::Event;
use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::GamingInfo;
use spectra_core::reactions::{NoParams, Registry};

use crate::{Config, run};

pub struct GamingFeature(pub Config);

impl Feature for GamingFeature {
    fn name(&self) -> &'static str {
        "gaming"
    }

    spectra_core::parts!(GamingInfo);

    fn reactions(&self) -> Registry {
        Registry::new().condition::<NoParams>(
            "game.active",
            "A game is on screen",
            |_, e| match e {
                Event::GameChanged(g) => Some(g.is_some()),
                _ => None,
            },
        )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let marks = ctx.dirs.state("games.json")?;
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0, Some(marks)))])
    }
}

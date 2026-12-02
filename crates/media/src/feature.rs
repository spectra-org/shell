//! The media widget as a daemon feature.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::{MediaInfo, MediaRequest, Mode};
use spectra_core::reactions::{NoParams, Registry};

use crate::{Config, run};

pub struct MediaFeature(pub Config);

impl Feature for MediaFeature {
    fn name(&self) -> &'static str {
        "media"
    }

    spectra_core::parts!(MediaInfo, MediaRequest);

    /// `pause_on_lock` and `[media.modes]` as settings of those modes.
    fn reactions(&self) -> Registry {
        let r = Registry::new()
            .setting(
                "media.paused",
                "Players pause while held; what Spectra paused resumes after",
                false,
            )
            .setting("media.hidden", "The media widget is hidden", false)
            .action::<NoParams>("media.pause", "Pause every playing player")
            .action::<NoParams>("media.play", "Play the active player")
            .hidden_in("media.hidden", &self.0.modes, "config: media.modes");
        if self.0.pause_on_lock {
            r.mode_set(
                Mode::Locked,
                "media.paused",
                true,
                "config: media.pause_on_lock",
            )
        } else {
            r
        }
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0))])
    }
}

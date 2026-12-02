//! Weather as a daemon feature: the system HTTP client, the report cached
//! in `weather.json`.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::WeatherInfo;

use crate::{Config, deps, run, system_http};

pub struct WeatherFeature(pub Config);

impl Feature for WeatherFeature {
    fn name(&self) -> &'static str {
        "weather"
    }

    spectra_core::parts!(WeatherInfo);

    /// `[weather.modes]` as `weather.hidden` on those modes.
    fn reactions(&self) -> spectra_core::reactions::Registry {
        spectra_core::reactions::Registry::new()
            .setting("weather.hidden", "The weather widget is hidden", false)
            .hidden_in("weather.hidden", &self.0.modes, "config: weather.modes")
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let deps = deps(&self.0, system_http());
        let cache = ctx.dirs.state("weather.json")?;
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0, deps, cache))])
    }
}

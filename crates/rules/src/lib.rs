//! Reactions (127): modes that hold settings, rules that fire actions,
//! all config data over the kinds the features register. Owned by no
//! feature; the core only carries the registration types.

pub mod command;
pub mod compile;
pub mod engine;
pub mod model;
pub mod node;
pub mod presets;
pub mod sun;
pub mod task;
#[cfg(test)]
mod testkit;
pub mod user;

pub use compile::{Compiled, Source, compile};

use spectra_core::feature::{Ctx, Feature, Task};

/// The engine as a daemon feature, built after every other feature
/// registered its kinds.
pub struct RulesFeature(pub Compiled);

/// `state.settings`: every registered setting as the active modes resolve
/// it, so the shell reads privacy and the like from one place.
#[derive(Clone, Debug, Default, PartialEq, serde::Serialize)]
pub struct SettingsInfo(pub std::collections::BTreeMap<String, serde_json::Value>);

spectra_core::part!(SettingsInfo = "settings");

impl Feature for RulesFeature {
    fn name(&self) -> &'static str {
        "rules"
    }

    /// Every setting's default, before the engine resolves the first time.
    fn defaults(&self) -> Vec<spectra_core::slice::Slice> {
        let all = self
            .0
            .registry
            .settings
            .iter()
            .map(|s| (s.key.to_string(), s.default.clone()))
            .collect();
        vec![
            spectra_core::slice::Slice::new(SettingsInfo(all)),
            spectra_core::slice::Slice::default_of::<engine::SharePrivacyInfo>(),
        ]
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let rolls = ctx.dirs.state("rules.json").ok();
        Ok(vec![Box::pin(task::run(ctx.bus.clone(), self.0, rolls))])
    }
}

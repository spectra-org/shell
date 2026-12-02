//! The colour scheme and look as a daemon feature: user schemes from the
//! config dir, `theme.json` for every app, the wallpaper analyses cached.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::{LookInfo, ThemeInfo};

use crate::{Files, LookConfig, ThemeConfig, run};

pub struct ThemeFeature {
    pub theme: ThemeConfig,
    pub look: LookConfig,
}

impl Feature for ThemeFeature {
    fn name(&self) -> &'static str {
        "theme"
    }

    spectra_core::parts!(ThemeInfo, LookInfo);

    fn reactions(&self) -> spectra_core::reactions::Registry {
        spectra_core::reactions::Registry::new()
            .setting(
                "theme.hold",
                "Wallpaper colours stay as they are: wallpaper changes recolour nothing (the safe sharing wallpaper never does anyway)",
                false,
            )
            .setting(
                "theme.mode",
                "Light or dark over `[theme] mode`: \"auto\" (from the wallpaper), \"dark\", \"light\"; with `source = \"scheme\"` the scheme file decides",
                None::<crate::ModeChoice>,
            )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let files = Files {
            schemes: ctx.dirs.config("schemes"),
            theme: ctx.dirs.state("theme.json").ok(),
            seeds: ctx.dirs.cache("theme-seeds.json").ok(),
            // 098: never the sharing wallpaper; the wallpaper list names it (120).
            hold_paths: Vec::new(),
        };
        Ok(vec![Box::pin(run(
            ctx.bus.clone(),
            self.theme,
            self.look,
            files,
        ))])
    }
}

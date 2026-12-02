//! Wallpapers as a daemon feature: picks in `wallpaper.json`, picker
//! thumbnails in the cache.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::{Mode, WallpaperMap};
use spectra_core::reactions::Registry;

use crate::{Config, run};

pub struct WallpaperFeature(pub Config);

/// `wallpaper.set`: as `spectra wallpaper set`.
#[derive(serde::Deserialize, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct SetParams {
    /// A picture, relative to `[wallpaper] dir` or absolute.
    pub path: String,
    /// One monitor (a name or a role); unset: every monitor.
    #[serde(default)]
    pub monitor: Option<String>,
}

impl Feature for WallpaperFeature {
    fn name(&self) -> &'static str {
        "wallpaper"
    }

    spectra_core::parts!(WallpaperMap);

    /// `[wallpaper.modes]` as `wallpaper.image` on those modes; the sharing
    /// one stays the share's safe picture (`privacy.share_wallpaper`).
    fn reactions(&self) -> Registry {
        let r = Registry::new()
            .setting(
                "wallpaper.image",
                "The picture every monitor shows while held (relative to [wallpaper] dir or absolute)",
                None::<String>,
            )
            .setting(
                "wallpaper.group",
                "A wallpaper set applied while held, as if picked (a saved or declared set's name; or { random = [...], every = \"45m\" }); a pick by hand stays until the next change; the picks from before come back when none is held",
                None::<String>,
            )
            .setting(
                "privacy.share_wallpaper",
                "Every monitor shows [wallpaper.modes] sharing (the sharing mode on without a share seen)",
                false,
            )
            .setting(
                "privacy.wallpaper",
                "The picker hides private folders and previews nothing (read by the shell)",
                false,
            )
            .action::<SetParams>("wallpaper.set", "Set a wallpaper");
        self.0
            .modes
            .iter()
            .filter(|(m, _)| **m != Mode::Sharing)
            .fold(r, |r, (m, p)| {
                r.mode_set(m.clone(), "wallpaper.image", p, "config: wallpaper.modes")
            })
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let state = ctx.dirs.state("wallpaper.json")?;
        let thumbs = ctx.dirs.cache("wallpaper-thumbs").ok();
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0, state, thumbs))])
    }
}

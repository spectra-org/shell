//! The music app's client as a daemon feature: the config as the service
//! reads it (music.toml first, else `[music]`), the service's socket, how to
//! start it (or have it take over from another build).

use spectra_core::feature::{Ctx, Dirs, Feature, Task};
use spectra_core::model::MusicInfo;
use spectra_music_core::{config, launch, paths};
use spectra_servicekit::installed;

use crate::{Opts, run};

pub struct MusicFeature;

impl Feature for MusicFeature {
    fn name(&self) -> &'static str {
        "music"
    }

    spectra_core::parts!(MusicInfo);

    fn reactions(&self) -> spectra_core::reactions::Registry {
        spectra_core::reactions::Registry::new().setting(
            "privacy.music",
            "The music app hides tracks, artists and covers ([music.modes] sharing says how)",
            false,
        )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), opts(&ctx.dirs)?))])
    }
}

fn opts(dirs: &Dirs) -> anyhow::Result<Opts> {
    let mut cfg = config::load(&config::source(&paths::env)).unwrap_or_else(|e| {
        eprintln!("music: config: {e:#}");
        Default::default()
    });
    let bin = launch::service_binary(&paths::env, launch::own_dir().as_deref());
    cfg.enable = installed::on(cfg.enable, cfg.enable_set, &bin);
    let socket = match paths::socket(&paths::env) {
        Some(s) => s,
        None => dirs.state("music/service.sock")?,
    };
    let log = dirs.state("music/service.log")?;
    Ok(Opts {
        socket,
        cfg,
        build: launch::Build::of_binary(&bin),
        spawn: Box::new(move |take_over| {
            let args: &[&str] = if take_over {
                &["serve", "--take-over"]
            } else {
                &["serve"]
            };
            launch::start_service(&paths::env, &bin, args, &log)
        }),
    })
}

//! The nextcloud app's client as a daemon feature: on where the app is
//! installed unless its config (nextcloud.toml or `[nextcloud]`) sets
//! `enable`; the service's socket, how to start it and open its window.

use spectra_core::feature::{Ctx, Dirs, Feature, Task};
use spectra_nextcloud_core::{config, launch, paths};
use spectra_servicekit::installed;

use crate::{NextcloudPart, Opts, run};

pub struct NextcloudFeature;

impl Feature for NextcloudFeature {
    fn name(&self) -> &'static str {
        "nextcloud"
    }

    spectra_core::parts!(NextcloudPart);

    /// Read by the shell's bar entry (folder names in its popout).
    fn reactions(&self) -> spectra_core::reactions::Registry {
        spectra_core::reactions::Registry::new().setting(
            "privacy.nextcloud",
            "The Nextcloud popout hides folder names, the account and the server",
            false,
        )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), opts(&ctx.dirs)?))])
    }
}

fn opts(dirs: &Dirs) -> anyhow::Result<Opts> {
    let cfg = config::load(&config::source(&paths::env)).unwrap_or_else(|e| {
        eprintln!("nextcloud: config: {e:#}");
        Default::default()
    });
    let bin = launch::service_binary(&paths::env, launch::own_dir().as_deref());
    let socket = match paths::socket(&paths::env) {
        Some(s) => s,
        None => dirs.state("nextcloud/service.sock")?,
    };
    let log = dirs.state("nextcloud/service.log")?;
    let app_log = dirs.state("nextcloud/app-open.log")?;
    let wanted = installed::on(cfg.enable, cfg.enable_set, &bin);
    let window_bin = bin.clone();
    Ok(Opts {
        build: launch::Build::of_binary(&bin),
        socket,
        wanted,
        spawn: Box::new(move || launch::start_service(&paths::env, &bin, &["serve"], &log)),
        open_window: Box::new(move || {
            launch::spawn_detached(&window_bin, &["app", "open"], &app_log).map(|_| ())
        }),
    })
}

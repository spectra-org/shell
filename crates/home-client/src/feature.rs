//! The home app's client as a daemon feature: wanted when home.toml (or
//! `[home]`) or an account added in the app turns it on, else where it is
//! installed; starts `spectra-home serve` detached.

use spectra_core::feature::{Ctx, Dirs, Feature, Task};
use spectra_home_core::{accounts, config, launch, paths};
use spectra_servicekit::installed;

use crate::{Opts, run};

pub struct HomeFeature;

impl Feature for HomeFeature {
    fn name(&self) -> &'static str {
        "home"
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), opts(&ctx.dirs)?))])
    }
}

fn opts(dirs: &Dirs) -> anyhow::Result<Opts> {
    let cfg = config::load(&config::source(&paths::env)).unwrap_or_else(|e| {
        eprintln!("home: config: {e:#}");
        Default::default()
    });
    let cfg = accounts::effective_in(&cfg, paths::state_dir(&paths::env).as_deref());
    let bin = launch::service_binary(&paths::env, launch::own_dir().as_deref());
    let socket = match paths::socket(&paths::env) {
        Some(s) => s,
        None => dirs.state("home/service.sock")?,
    };
    let log = dirs.state("home/service.log")?;
    Ok(Opts {
        socket,
        build: launch::Build::of_binary(&bin),
        // On even without an account: the app's Accounts page needs the
        // service to add the first one.
        wanted: installed::on(cfg.enable, cfg.enable_set, &bin),
        spawn: Box::new(move || launch::start_service(&paths::env, &bin, &["serve"], &log)),
    })
}

//! The connect app's client as a daemon feature: on where the connect app is
//! enabled (connect.toml or `[connect]`) or installed; starts `spectra-connect
//! serve` detached and opens its window with `spectra-connect app open` (or `messages`).

use spectra_connect_core::{config, launch, paths};
use spectra_core::feature::{Ctx, Dirs, Feature, Task};
use spectra_core::model::ConnectInfo;
use spectra_servicekit::installed;

use crate::{Opts, run};

pub struct ConnectFeature;

impl Feature for ConnectFeature {
    fn name(&self) -> &'static str {
        "connect"
    }

    spectra_core::parts!(ConnectInfo);

    fn reactions(&self) -> spectra_core::reactions::Registry {
        crate::kinds::registry()
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), opts(&ctx.dirs)?))])
    }
}

fn opts(dirs: &Dirs) -> anyhow::Result<Opts> {
    let cfg = config::load(&config::source(&paths::env)).unwrap_or_else(|e| {
        eprintln!("connect: config: {e:#}");
        Default::default()
    });
    let bin = launch::service_binary(&paths::env, launch::own_dir().as_deref());
    let socket = match paths::socket(&paths::env) {
        Some(s) => s,
        None => dirs.state("connect/service.sock")?,
    };
    let log = dirs.state("connect/service.log")?;
    let app_log = dirs.state("connect/app.log")?;
    let app_bin = bin.clone();
    let build = launch::Build::of_binary(&bin);
    Ok(Opts {
        socket,
        wanted: installed::on(cfg.enable, cfg.enable_set, &bin),
        build,
        spawn: Box::new(move || launch::start_service(&paths::env, &bin, &["serve"], &log)),
        window: Box::new(move |args: &[String]| {
            let args: Vec<&str> = args.iter().map(String::as_str).collect();
            launch::spawn_detached(&app_bin, &args, &app_log).map(|_| ())
        }),
        config: cfg,
    })
}

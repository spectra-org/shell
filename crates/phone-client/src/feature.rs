//! The phone app's client as a daemon feature: on where the phone app is
//! enabled (phone.toml or `[phone]`) or installed; starts `spectra-phone
//! serve` detached and opens its messages window with `spectra-phone app`.

use spectra_core::feature::{Ctx, Dirs, Feature, Task};
use spectra_core::model::PhoneInfo;
use spectra_phone_core::{config, launch, paths};
use spectra_servicekit::installed;

use crate::{Opts, run};

pub struct PhoneFeature;

impl Feature for PhoneFeature {
    fn name(&self) -> &'static str {
        "phone"
    }

    spectra_core::parts!(PhoneInfo);

    fn reactions(&self) -> spectra_core::reactions::Registry {
        crate::kinds::registry()
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), opts(&ctx.dirs)?))])
    }
}

fn opts(dirs: &Dirs) -> anyhow::Result<Opts> {
    let cfg = config::load(&config::source(&paths::env)).unwrap_or_else(|e| {
        eprintln!("phone: config: {e:#}");
        Default::default()
    });
    let bin = launch::service_binary(&paths::env, launch::own_dir().as_deref());
    let socket = match paths::socket(&paths::env) {
        Some(s) => s,
        None => dirs.state("phone/service.sock")?,
    };
    let log = dirs.state("phone/service.log")?;
    let app_log = dirs.state("phone/app.log")?;
    let app_bin = bin.clone();
    let build = launch::Build::of_binary(&bin);
    Ok(Opts {
        socket,
        wanted: installed::on(cfg.enable, cfg.enable_set, &bin),
        device: cfg.device.trim().to_string(),
        build,
        spawn: Box::new(move || launch::start_service(&paths::env, &bin, &["serve"], &log)),
        messages: Box::new(move || {
            launch::spawn_detached(&app_bin, &["app", "open"], &app_log).map(|_| ())
        }),
    })
}

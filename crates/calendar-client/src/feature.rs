//! The calendar app's client as a daemon feature: the config as the service
//! reads it (calendar.toml first, else `[calendar]`, with the accounts added
//! in the app), the service's socket, how to start it.

use spectra_calendar_core::{accounts, config, launch, paths};
use spectra_core::feature::{Ctx, Dirs, Feature, Task};
use spectra_core::model::CalendarInfo;
use spectra_servicekit::installed;

use crate::{Opts, run};

pub struct CalendarFeature;

impl Feature for CalendarFeature {
    fn name(&self) -> &'static str {
        "calendar"
    }

    spectra_core::parts!(CalendarInfo);

    fn reactions(&self) -> spectra_core::reactions::Registry {
        spectra_core::reactions::Registry::new().setting(
            "privacy.calendar",
            "The calendar shows events as busy or hides them ([calendar.modes] sharing says which)",
            false,
        )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![Box::pin(run(ctx.bus.clone(), opts(&ctx.dirs)?))])
    }
}

fn opts(dirs: &Dirs) -> anyhow::Result<Opts> {
    let cfg = config::load(&config::source(&paths::env)).unwrap_or_else(|e| {
        eprintln!("calendar: config: {e:#}");
        Default::default()
    });
    let mut cfg = accounts::effective_in(&cfg, paths::state_dir(&paths::env).as_deref());
    let bin = launch::service_binary(&paths::env, launch::own_dir().as_deref());
    cfg.enable = installed::on(cfg.enable, cfg.enable_set, &bin);
    let socket = match paths::socket(&paths::env) {
        Some(s) => s,
        None => dirs.state("calendar/service.sock")?,
    };
    let log = dirs.state("calendar/service.log")?;
    Ok(Opts {
        build: launch::Build::of_binary(&bin),
        socket,
        cfg,
        spawn: Box::new(move || launch::start_service(&paths::env, &bin, &["serve"], &log)),
    })
}

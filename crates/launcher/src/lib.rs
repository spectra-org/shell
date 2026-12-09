//! Launcher module: persisted launch counts, the commands
//! mode's rows and running them, the calculator; published for clients.

pub mod feature;
pub use feature::LauncherFeature;

pub mod calc;
pub mod commands;
pub mod config;
pub mod counts;
pub mod tap;
#[cfg(test)]
mod tests;

use std::future::Future;
use std::path::{Path, PathBuf};
use std::pin::Pin;
use std::sync::Arc;

use commands::Features;
use commands::power::PowerAvail;
use commands::runner::Runner;
pub use config::Config;
use counts::Counts;
use spectra_core::bus::{Bus, Event};
use spectra_core::fsutil::write_atomic;
use spectra_core::launch::Launch;
use spectra_core::model::LauncherInfo;
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;

/// What logind allows, asked off the start path: the rows are published at
/// once without hibernate/firmware and again when it answers.
pub type PowerProbe = Pin<Box<dyn Future<Output = PowerAvail> + Send>>;

/// What the daemon knows outside `[launcher]`.
pub struct Deps {
    pub features: Features,
    pub probe: Option<PowerProbe>,
    pub runner: Arc<dyn Runner>,
}

pub fn run(
    bus: Bus,
    cfg: Config,
    state_path: PathBuf,
    deps: Deps,
) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut counts = load_saved(&state_path);
        let mut avail = PowerAvail::default();
        let (probe_tx, mut probe_rx) = mpsc::unbounded_channel::<PowerAvail>();
        if let Some(probe) = deps.probe {
            spectra_core::rt::spawn(async move {
                let _ = probe_tx.send(probe.await);
            });
        }
        let publish = |counts: &Counts, avail: PowerAvail| {
            bus.publish(Event::LauncherChanged(Arc::new(LauncherInfo {
                counts: counts.map().clone(),
                hidden: cfg.hidden.clone(),
                terminal: cfg.terminal.clone(),
                look: cfg.look,
                position: cfg.position,
                favourites: cfg.favourites.clone(),
                prefix: cfg.prefix.clone(),
                commands: commands::registry::build(&cfg, deps.features, avail),
                countdown_s: cfg.power.countdown_s,
                super_tap: cfg.super_tap,
            })));
        };
        publish(&counts, avail);
        loop {
            let ev = spectra_core::rt::select! {
                Some(a) = probe_rx.recv() => {
                    if a != avail {
                        avail = a;
                        publish(&counts, avail);
                    }
                    continue;
                }
                ev = rx.recv() => ev,
            };
            match ev {
                Ok(Event::Client(ClientMsg::Launched { app })) => {
                    if counts.bump(&app) {
                        if let Err(e) = write_atomic(&state_path, &counts.save()) {
                            eprintln!("launcher: could not save {}: {e}", state_path.display());
                        }
                        publish(&counts, avail);
                    }
                }
                Ok(Event::Client(ClientMsg::Launch {
                    app,
                    argv,
                    cwd,
                    env,
                })) => {
                    if counts.bump(&app) {
                        if let Err(e) = write_atomic(&state_path, &counts.save()) {
                            eprintln!("launcher: could not save {}: {e}", state_path.display());
                        }
                        publish(&counts, avail);
                    }
                    let l = Launch {
                        name: app,
                        argv,
                        cwd: cwd.map(PathBuf::from),
                        env,
                    };
                    if let Err(e) = deps.runner.run(&l) {
                        eprintln!("launcher: could not start {}: {e}", l.name);
                    }
                }
                Ok(Event::Client(ClientMsg::LauncherRun { id })) => {
                    match commands::argv(&cfg, avail, &id) {
                        Some(argv) => {
                            eprintln!("launcher: running {id}");
                            if let Err(e) = deps.runner.run(&Launch {
                                name: commands::runner::row_name(&argv),
                                argv: argv.clone(),
                                ..Launch::default()
                            }) {
                                eprintln!("launcher: {id}: could not start {}: {e}", argv[0]);
                            }
                        }
                        None => eprintln!("launcher: no command to run for {id}"),
                    }
                }
                Ok(_) => {}
                Err(RecvError::Lagged(n)) => eprintln!("launcher: bus lagged, skipped {n} events"),
                Err(RecvError::Closed) => return Ok(()),
            }
        }
    }
}

fn load_saved(path: &Path) -> Counts {
    spectra_core::choices::load_with(path, "launcher", |b| {
        Counts::load(std::str::from_utf8(b).ok()?)
    })
}

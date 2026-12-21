use std::future::Future;
use std::path::{Path, PathBuf};
use std::pin::Pin;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::rt::JoinSet;
use spectra_core::rt::net::UnixListener;

use crate::config::{self, Config};
use crate::{server, watch};

pub use spectra_core::feature::Task;

/// The module tasks built from a config.
pub type Started = Pin<Box<dyn Future<Output = anyhow::Result<Vec<Task>>>>>;

/// Hot reload: which file to watch and how to start the modules for a
/// new config (the daemon calls it again after stopping the old ones).
pub struct Reload {
    pub config: PathBuf,
    pub start: Box<dyn FnMut(Bus, Config) -> Started>,
    pub interval: Duration,
    pub quiet: Duration,
}

/// Runs the socket server and `tasks` concurrently until `shutdown`
/// resolves (Ok) or any task fails (that error). The socket file is
/// removed on every exit path.
///
/// The caller creates every module future before calling this, so each has
/// already subscribed to the bus; the server subscribes here, before any
/// task is spawned.
pub async fn run(
    path: &Path,
    listener: UnixListener,
    bus: Bus,
    tasks: Vec<Task>,
    shutdown: impl Future<Output = ()>,
) -> anyhow::Result<()> {
    run_reloading(path, listener, bus, tasks, None, shutdown).await
}

/// `run`, and with `reload` also a config watcher: a settled change
/// is loaded and validated as at startup; valid, the module tasks are
/// stopped and started again with it (the socket and clients stay); invalid,
/// nothing changes and `config_error` is published until a valid one comes.
pub async fn run_reloading(
    path: &Path,
    listener: UnixListener,
    bus: Bus,
    tasks: Vec<Task>,
    reload: Option<Reload>,
    shutdown: impl Future<Output = ()>,
) -> anyhow::Result<()> {
    let mut server = JoinSet::new();
    server.spawn(server::serve(listener, bus.clone()));
    let mut modules = JoinSet::new();
    for t in tasks {
        modules.spawn(t);
    }
    let mut held = bus.subscribe();
    let result = supervise(&bus, &mut held, &mut server, &mut modules, reload, shutdown).await;
    server.abort_all();
    // Wait for the modules to drop their state (the plugins' children die
    // with it), briefly: a stuck one must not hold the exit.
    let _ = spectra_core::rt::time::timeout(STOP_WAIT, modules.shutdown()).await;
    let _ = std::fs::remove_file(path);
    result
}

async fn supervise(
    bus: &Bus,
    held: &mut spectra_core::rt::sync::broadcast::Receiver<Event>,
    server: &mut JoinSet<anyhow::Result<()>>,
    modules: &mut JoinSet<anyhow::Result<()>>,
    reload: Option<Reload>,
    shutdown: impl Future<Output = ()>,
) -> anyhow::Result<()> {
    let (tx, mut changes) = spectra_core::rt::sync::mpsc::channel::<()>(1);
    let mut watcher = JoinSet::new();
    // Battery mode slows the config polls.
    let (slow_tx, slow) = spectra_core::rt::sync::watch::channel(false);
    let mut reload = reload.map(|r| {
        let rules = watch::rules_dir(&r.config);
        watcher.spawn(watch::poll_dir(
            rules,
            r.interval,
            r.quiet,
            slow.clone(),
            tx.clone(),
        ));
        watcher.spawn(watch::poll(r.config.clone(), r.interval, r.quiet, slow, tx));
        let applied = watch::snapshot(&r.config);
        (r, applied)
    });
    let mut error_shown = false;
    // A module holds something to send before it stops.
    let mut hold = false;
    let mut shutdown = std::pin::pin!(shutdown);
    loop {
        spectra_core::select! {
            () = &mut shutdown => {
                flush(bus, held, hold).await;
                return Ok(());
            }
            ev = held.recv() => {
                match ev {
                    Ok(Event::FlushHold(b)) => hold = b,
                    Ok(Event::PowerChanged { now, .. }) => {
                        slow_tx.send_if_modified(|s| std::mem::replace(s, now.battery_mode) != now.battery_mode);
                    }
                    _ => {}
                }
            }
            r = first_failure(server) => return r,
            e = module_failure(modules) => return Err(e),
            Some(()) = changes.recv() => {
                let Some((r, applied)) = &mut reload else { continue };
                let text = watch::snapshot(&r.config);
                if text == *applied {
                    // Touched, or back to the running config.
                    if error_shown {
                        error_shown = false;
                        eprintln!("spectra: config valid again (unchanged)");
                        bus.publish(Event::ConfigError(None));
                    }
                    continue;
                }
                match config::load_from(&r.config) {
                    Ok(cfg) => {
                        flush(bus, held, hold).await;
                        hold = false;
                        modules.abort_all();
                        while modules.join_next().await.is_some() {}
                        let tasks = (r.start)(bus.clone(), cfg).await?;
                        bus.publish(Event::ConfigReloaded);
                        for t in tasks {
                            modules.spawn(t);
                        }
                        *applied = text;
                        error_shown = false;
                        eprintln!("spectra: config reloaded");
                    }
                    Err(e) => {
                        let msg = format!("{e:#}");
                        eprintln!("spectra: config not reloaded, keeping the running one: {msg}");
                        error_shown = true;
                        bus.publish(Event::ConfigError(Some(msg)));
                    }
                }
            }
        }
    }
}

/// How long the daemon waits for its modules to stop at exit.
pub const STOP_WAIT: Duration = Duration::from_secs(2);

/// How long the daemon waits for held writes before stopping the modules.
pub const FLUSH_WAIT: Duration = Duration::from_secs(5);

/// With something held, asks the modules to send it now and waits for
/// `FlushHold(false)`, `FLUSH_WAIT` at most.
async fn flush(
    bus: &Bus,
    held: &mut spectra_core::rt::sync::broadcast::Receiver<Event>,
    hold: bool,
) {
    if !hold {
        return;
    }
    bus.publish(Event::Flush);
    let done = async {
        loop {
            match held.recv().await {
                Ok(Event::FlushHold(false))
                | Err(spectra_core::rt::sync::broadcast::error::RecvError::Closed) => {
                    return;
                }
                _ => {}
            }
        }
    };
    if spectra_core::rt::time::timeout(FLUSH_WAIT, done)
        .await
        .is_err()
    {
        eprintln!("spectra: held writes not confirmed; they go out at the next start");
    }
}

/// The first module error; never resolves while the modules run or end well.
async fn module_failure(set: &mut JoinSet<anyhow::Result<()>>) -> anyhow::Error {
    loop {
        match set.join_next().await {
            Some(Ok(Ok(()))) => {}
            Some(Ok(Err(e))) => return e,
            Some(Err(e)) if e.is_cancelled() => {}
            Some(Err(e)) => return e.into(),
            None => std::future::pending().await,
        }
    }
}

async fn first_failure(set: &mut JoinSet<anyhow::Result<()>>) -> anyhow::Result<()> {
    while let Some(done) = set.join_next().await {
        match done {
            Ok(Ok(())) => {}
            Ok(Err(e)) => return Err(e),
            Err(e) => return Err(e.into()),
        }
    }
    Ok(())
}

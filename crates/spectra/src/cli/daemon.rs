//! `spectra daemon` and `spectra shell` (058): the daemon in this process,
//! with `shell` qs as its child.

use std::future::Future;
use std::path::PathBuf;
use std::pin::Pin;

use spectra_core::bus::Bus;
use spectra_core::rt::stream::StreamExt;

use crate::{config, daemon, features, server, shell, startup};

/// Resolves on SIGTERM or SIGINT.
pub fn signal_shutdown() -> anyhow::Result<Pin<Box<dyn Future<Output = ()>>>> {
    let mut sigs =
        async_signal::Signals::new([async_signal::Signal::Term, async_signal::Signal::Int])?;
    Ok(Box::pin(async move {
        sigs.next().await;
    }))
}

pub async fn shell(
    path: PathBuf,
    detach: bool,
    qs: Option<PathBuf>,
    shell_dir: Option<PathBuf>,
) -> anyhow::Result<()> {
    if detach {
        let args: Vec<_> = std::env::args_os()
            .skip(1)
            .filter(|a| a != "-d" && a != "--detach")
            .collect();
        let log = spectra_core::feature::Dirs::from_env().state("shell.log")?;
        let pid = shell::detach(args, &log)?;
        println!("spectra shell started (pid {pid}), log: {}", log.display());
        return Ok(());
    }
    let spec = shell::Spec {
        qs: shell::resolve_qs(qs, std::env::var_os("SPECTRA_QS")),
        shell_dir: shell::resolve_shell_dir(
            shell_dir,
            std::env::var_os("SPECTRA_SHELL_DIR"),
            std::env::current_exe().ok().as_deref(),
            |p| p.is_dir(),
        ),
        config: config::path(),
    };
    if std::os::unix::net::UnixStream::connect(&path).is_ok() {
        anyhow::bail!(
            "spectra is already running (daemon socket {} is taken)",
            path.display()
        );
    }
    let mut sigs = async_signal::Signals::new([
        async_signal::Signal::Term,
        async_signal::Signal::Int,
        async_signal::Signal::Hup,
    ])?;
    let (stop_tx, stop_rx) = spectra_core::rt::sync::oneshot::channel::<()>();
    let (down_tx, down_rx) = spectra_core::rt::sync::oneshot::channel::<()>();
    let daemon_fut = run(
        path,
        Box::pin(async move {
            let _ = down_rx.await;
        }),
    );
    let mut daemon_fut = std::pin::pin!(daemon_fut);
    let sup = shell::supervise(spec, stop_rx);
    let mut sup = std::pin::pin!(sup);
    spectra_core::select! {
        r = &mut daemon_fut => {
            let _ = stop_tx.send(());
            let _ = sup.await;
            r
        }
        r = &mut sup => {
            let _ = down_tx.send(());
            let _ = daemon_fut.await;
            r
        }
        _ = sigs.next() => {
            let _ = stop_tx.send(());
            let _ = sup.await;
            let _ = down_tx.send(());
            daemon_fut.await
        }
    }
}

pub async fn run(path: PathBuf, shutdown: Pin<Box<dyn Future<Output = ()>>>) -> anyhow::Result<()> {
    crate::legacy::log_hints();
    crate::debug_wakes::start();
    startup::mark("daemon starting");
    let cfg = config::load()?;
    startup::mark("config loaded");
    let listener = server::bind(&path)?;
    startup::mark("socket bound");
    let bus = Bus::new();
    let tasks = features::start(bus.clone(), cfg, true).await?;
    startup::mark("modules created");
    // Hot reload (059): later configs start the modules again (no lock at start).
    let reload = config::path().map(|config| daemon::Reload {
        config,
        start: Box::new(|bus, cfg| Box::pin(features::start(bus, cfg, false))),
        interval: crate::watch::INTERVAL,
        quiet: crate::watch::QUIET,
    });
    daemon::run_reloading(&path, listener, bus, tasks, reload, shutdown).await
}

//! Lock module: validates `[lock]`, resolves the per-monitor views,
//! turns lock requests into `LockWanted`, runs `on_lock`/`on_unlock`, and
//! holds sleep until the shell reports locked.

pub mod feature;
pub use feature::LockFeature;

mod config;
pub mod fingerprint;
pub mod keyring;
pub mod logind;
pub mod resolve;
pub mod upower;

pub use config::{Config, Override};

use std::future::Future;
use std::path::{Path, PathBuf};
use std::process::Stdio;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{LockInfo, Monitor, Roles};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::Instant;

/// How long a command may run before the next queued one starts anyway.
const COMMAND_WAIT: Duration = Duration::from_secs(10);

/// What logind's sleep adapter is told.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SleepCmd {
    /// Let the machine sleep (drop the delay inhibitor).
    Release,
    /// Take a new delay inhibitor (after waking).
    Inhibit,
}

/// The sleep adapter's channels. In `signals`, `true` is `PrepareForSleep(true)`.
pub struct Sleep {
    pub signals: mpsc::Receiver<bool>,
    pub cmds: mpsc::Sender<SleepCmd>,
}

fn compute(cfg: &Config, monitors: &[Monitor], roles: &Option<Roles>) -> LockInfo {
    match roles {
        Some(r) => resolve::lock_info(cfg, monitors, r),
        // Until roles are known: default view everywhere, field on every monitor.
        None => LockInfo {
            monitors: Default::default(),
            input_monitors: Vec::new(),
            ..resolve::lock_info(cfg, &[], &Roles::default())
        },
    }
}

/// Runs queued commands in order. Each is reaped; one still running after
/// `COMMAND_WAIT` is reaped in the background and the queue moves on.
fn command_runner() -> mpsc::UnboundedSender<Vec<String>> {
    let (tx, mut rx) = mpsc::unbounded_channel::<Vec<String>>();
    spectra_core::rt::spawn(async move {
        while let Some(argv) = rx.recv().await {
            let spawned = spectra_core::rt::process::Command::new(&argv[0])
                .args(&argv[1..])
                .stdin(Stdio::null())
                .spawn();
            let mut child = match spawned {
                Ok(c) => c,
                Err(e) => {
                    eprintln!("lock: {}: {e}", argv[0]);
                    continue;
                }
            };
            if spectra_core::rt::time::timeout(COMMAND_WAIT, child.status())
                .await
                .is_err()
            {
                eprintln!(
                    "lock: {} still running after {} s; not waiting",
                    argv[0],
                    COMMAND_WAIT.as_secs()
                );
                spectra_core::rt::spawn(async move {
                    let _ = child.status().await;
                });
            }
        }
    });
    tx
}

/// The once-per-session marker. `None` when either input is missing:
/// then there is no once-only guarantee and the lock is requested at every start.
pub fn at_start_marker(runtime_dir: Option<&Path>, instance: Option<&str>) -> Option<PathBuf> {
    Some(
        runtime_dir?
            .join("spectra")
            .join(format!("locked-at-start-{}", instance?)),
    )
}

/// Writes the once-per-session marker. A failure is logged only: it never
/// affects locking.
fn write_marker(m: &Path) {
    if let Some(dir) = m.parent()
        && let Err(e) = std::fs::create_dir_all(dir)
    {
        eprintln!("lock: at_start marker {}: {e}", m.display());
        return;
    }
    match std::fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(m)
    {
        Ok(_) => {}
        Err(e) if e.kind() == std::io::ErrorKind::AlreadyExists => {}
        Err(e) => eprintln!("lock: at_start marker {}: {e}", m.display()),
    }
}

pub fn run(
    bus: Bus,
    cfg: Config,
    sleep: Option<Sleep>,
) -> impl Future<Output = anyhow::Result<()>> {
    run_with(bus, cfg, std::future::ready(sleep))
}

/// `run` with the logind connection still to come: subscribes now and
/// waits for `sleep` itself, so a slow system bus holds neither the other
/// modules nor the daemon's first state; events published meanwhile wait in
/// the subscription.
pub fn run_with(
    bus: Bus,
    cfg: Config,
    sleep: impl Future<Output = Option<Sleep>>,
) -> impl Future<Output = anyhow::Result<()>> {
    run_probed(bus, cfg, sleep, std::future::ready(true))
}

/// `run_with` plus the UPower probe: without UPower the shell is told so
/// (the battery card then shows only the phone).
pub fn run_probed(
    bus: Bus,
    mut cfg: Config,
    sleep: impl Future<Output = Option<Sleep>>,
    upower: impl Future<Output = bool>,
) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let (sleep, upower) = spectra_core::rt::future::zip(sleep, upower).await;
        cfg.upower = upower;
        let commands = command_runner();
        let (mut signals, cmds) = match sleep {
            Some(s) => (Some(s.signals), Some(s.cmds)),
            None => (None, None),
        };
        let hold_sleep = cfg.enable && cfg.before_sleep && cmds.is_some();
        if !hold_sleep && let Some(c) = &cmds {
            let _ = c.send(SleepCmd::Release).await;
        }
        let send_cmd = async |c: SleepCmd| {
            if let Some(tx) = &cmds {
                let _ = tx.send(c).await;
            }
        };

        let mut monitors: Vec<Monitor> = Vec::new();
        let mut roles: Option<Roles> = None;
        let mut last = compute(&cfg, &monitors, &roles);
        bus.publish(Event::slice(last.clone()));

        let mut locked = false;
        let mut want = false;
        // Set while sleep waits for the lock.
        let mut deadline: Option<Instant> = None;
        let request = |want: &mut bool, locked: bool| {
            if cfg.enable && !locked && !*want {
                *want = true;
                bus.publish(Event::slice(spectra_core::model::LockRequest(true)));
            }
        };

        // Marker to write once the lock is confirmed: a restart before
        // that must request the lock again.
        let mut pending_marker: Option<PathBuf> = None;
        // At once: from the at-start request until the first unlock, and while a
        // sleep is coming.
        let mut starting = false;
        let mut sleeping = false;
        let mut at_once = false;
        let show_at_once = |at_once: &mut bool, next: bool| {
            if *at_once != next {
                *at_once = next;
                bus.publish(Event::slice(spectra_core::model::LockAtOnce(next)));
            }
        };
        if cfg.enable
            && cfg.at_start
            && cfg.first_start
            && !cfg.at_start_marker.as_ref().is_some_and(|m| m.exists())
        {
            request(&mut want, locked);
            pending_marker = cfg.at_start_marker.clone();
            starting = true;
            show_at_once(&mut at_once, true);
        }

        loop {
            let timer = async {
                match deadline {
                    Some(d) => spectra_core::rt::time::sleep_until(d).await,
                    None => std::future::pending().await,
                }
            };
            let signal = async {
                match signals.as_mut() {
                    Some(s) => s.recv().await,
                    None => std::future::pending().await,
                }
            };
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::WindowsChanged(s)) => monitors = s.monitors,
                    Ok(Event::RolesChanged(r)) => roles = Some(r),
                    Ok(Event::LockRequest) => {
                        request(&mut want, locked);
                        continue;
                    }
                    // Only an explicit failure drops the request: a plain
                    // `locked:false` comes with every connect.
                    Ok(Event::Client(ClientMsg::LockFailed)) => {
                        if want {
                            want = false;
                            bus.publish(Event::slice(spectra_core::model::LockRequest(false)));
                        }
                        continue;
                    }
                    Ok(Event::LockChanged(l)) => {
                        if l == locked {
                            continue;
                        }
                        locked = l;
                        if !l {
                            starting = false;
                            show_at_once(&mut at_once, sleeping);
                        }
                        if l && let Some(m) = pending_marker.take() {
                            write_marker(&m);
                        }
                        let list = if l {
                            if want {
                                want = false;
                                bus.publish(Event::slice(spectra_core::model::LockRequest(false)));
                            }
                            if deadline.take().is_some() {
                                send_cmd(SleepCmd::Release).await;
                            }
                            &cfg.on_lock
                        } else {
                            &cfg.on_unlock
                        };
                        for argv in list {
                            let _ = commands.send(argv.clone());
                        }
                        continue;
                    }
                    Ok(_) => continue,
                    Err(RecvError::Lagged(n)) => {
                        eprintln!("lock: bus lagged, skipped {n} events");
                        continue;
                    }
                    Err(RecvError::Closed) => return Ok(()),
                },
                s = signal => {
                    match s {
                        None => signals = None,
                        Some(_) if !hold_sleep => {}
                        Some(going) => {
                            sleeping = going;
                            show_at_once(&mut at_once, starting || going);
                            if !going {
                                deadline = None;
                                send_cmd(SleepCmd::Inhibit).await;
                            } else if locked {
                                send_cmd(SleepCmd::Release).await;
                            } else {
                                request(&mut want, locked);
                                deadline =
                                    Some(Instant::now() + Duration::from_millis(cfg.sleep_wait_ms));
                            }
                        }
                    }
                    continue;
                }
                _ = timer => {
                    deadline = None;
                    eprintln!("lock: not locked within {} ms; sleeping anyway", cfg.sleep_wait_ms);
                    send_cmd(SleepCmd::Release).await;
                    continue;
                }
            }
            let next = compute(&cfg, &monitors, &roles);
            if next != last {
                last = next.clone();
                bus.publish(Event::slice(next));
            }
        }
    }
}

#[cfg(test)]
mod tests;

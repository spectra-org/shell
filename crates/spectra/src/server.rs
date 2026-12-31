mod dispatch;
mod game;
mod rules;

use std::path::{Path, PathBuf};
use std::sync::Arc;

use anyhow::Context;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{LauncherInfo, Notif, WallpaperList, WeatherForecast};
use spectra_core::protocol::{PROTOCOL_VERSION, ServerMsg, State};
use spectra_core::rt::io::AsyncWriteExt;
use spectra_core::rt::net::{UnixListener, UnixStream};
use spectra_core::rt::sync::watch;

/// `SPECTRA_SOCKET`, else `$XDG_RUNTIME_DIR/spectra.sock`. No world-writable
/// fallback: a predictable path in `/tmp` could be spoofed by another user.
pub fn socket_path() -> anyhow::Result<PathBuf> {
    if let Some(p) = std::env::var_os("SPECTRA_SOCKET") {
        return Ok(p.into());
    }
    let dir = std::env::var_os("XDG_RUNTIME_DIR")
        .ok_or_else(|| anyhow::anyhow!("XDG_RUNTIME_DIR is unset; set SPECTRA_SOCKET"))?;
    Ok(PathBuf::from(dir).join("spectra.sock"))
}

pub fn bind(path: &Path) -> anyhow::Result<UnixListener> {
    if path.exists() {
        if std::os::unix::net::UnixStream::connect(path).is_ok() {
            anyhow::bail!("spectra daemon already running at {}", path.display());
        }
        std::fs::remove_file(path).with_context(|| format!("removing stale {}", path.display()))?;
    }
    UnixListener::bind(path).with_context(|| format!("binding {}", path.display()))
}

/// Back to the default; true if that changed anything.
fn reset<T: Default + PartialEq>(v: &mut Arc<T>) -> bool {
    if **v == T::default() {
        return false;
    }
    *v = Arc::new(T::default());
    true
}

fn line(msg: &ServerMsg) -> String {
    let mut s = serde_json::to_string(msg).expect("serializable");
    s.push('\n');
    s
}

/// How long after a config reload the server keeps showing what the old
/// modules published while the new ones republish. Longer than the slowest
/// module's first publish (stats: 2 s).
pub const SETTLE: std::time::Duration = std::time::Duration::from_secs(3);

/// The state plus the reload generation: a client that sees a new generation
/// gets a fresh `hello` before the state.
/// `ready`: the first state may go out.
#[derive(Clone, Default)]
struct Snap {
    generation: u64,
    state: State,
    ready: bool,
}

/// How long the daemon's first state may wait for the wallpaper and the bar,
/// so a shell showing its cached state never sees an empty one between.
/// Both come within ~20 ms normally (the wallpaper after Hyprland's first
/// snapshot); this is only the cap when Hyprland does not answer.
pub const STARTUP_GATE: std::time::Duration = std::time::Duration::from_millis(1500);

/// How long a gone client's reader may still read what it sent.
const DRAIN: std::time::Duration = std::time::Duration::from_secs(1);

/// The state being rebuilt from the new modules' events after a reload,
/// and which side channels they republished.
struct Fresh {
    state: State,
    history: bool,
    wallpapers: bool,
    weather: bool,
}

/// Subscribes to the bus synchronously (when called), not on first poll.
pub fn serve(
    listener: UnixListener,
    bus: Bus,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    serve_gated(listener, bus, SETTLE, STARTUP_GATE)
}

/// `serve` with a settle window of `settle` after a `ConfigReloaded`: until
/// it ends, clients keep the old values for anything the new modules have not
/// republished; then those values are dropped (a module turned off leaves
/// nothing stale behind).
pub fn serve_with(
    listener: UnixListener,
    bus: Bus,
    settle: std::time::Duration,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    serve_gated(listener, bus, settle, std::time::Duration::ZERO)
}

/// `serve_with`, and clients get their first state (after `hello`) only once
/// the wallpaper and the bar have been published, or `gate` after the start.
/// A zero `gate`: at once.
pub fn serve_gated(
    listener: UnixListener,
    bus: Bus,
    settle: std::time::Duration,
    gate: std::time::Duration,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    let first = Snap {
        ready: gate.is_zero(),
        ..Snap::default()
    };
    let (tx, state_rx) = watch::channel(first.clone());
    // `None` until the notifications module first publishes: not serving.
    let (hist_tx, hist_rx) = watch::channel(None::<Arc<Vec<Notif>>>);
    // Seeded with defaults so `launcher` never errors or hangs before the module publishes.
    let (launcher_tx, launcher_rx) = watch::channel(Arc::new(LauncherInfo::default()));
    // Seeded empty; the wallpaper module publishes the real list.
    let (wall_tx, wall_rx) = watch::channel(Arc::new(WallpaperList::default()));
    // Seeded empty; the weather module publishes the real forecast.
    let (weather_tx, weather_rx) = watch::channel(Arc::new(WeatherForecast::default()));
    let (router, hub) = crate::nodes::router(bus.clone());
    async move {
        // The router's task (and its nodes) end with the server.
        let _hub = Aborts(spectra_core::rt::spawn(hub));
        crate::startup::mark("serving");
        let mut seen = std::collections::HashSet::new();
        let mut snap = first;
        let mut fresh: Option<Fresh> = None;
        let settled = spectra_core::rt::time::sleep(settle);
        let mut settled = std::pin::pin!(settled);
        let mut wanted = crate::startup::FirstState::default();
        let deadline = spectra_core::rt::time::sleep(gate);
        let mut deadline = std::pin::pin!(deadline);
        loop {
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::ConfigReloaded) => {
                        router.reload(crate::nodes::config_json());
                        fresh = Some(Fresh {
                            state: State {
                                // Keeps rising, so clients still see each change.
                                history_rev: snap.state.history_rev,
                                ..State::default()
                            },
                            history: false,
                            wallpapers: false,
                            weather: false,
                        });
                        settled.as_mut().reset(spectra_core::rt::time::Instant::now() + settle);
                        // A reload means a valid config is in use.
                        snap.state.config_error = None;
                        snap.generation += 1;
                        tx.send_replace(snap.clone());
                    }
                    Ok(e) => {
                        if let Event::HistoryChanged(h) = &e {
                            hist_tx.send_replace(Some(h.clone()));
                        }
                        if let Event::LauncherChanged(i) = &e {
                            launcher_tx.send_replace(i.clone());
                        }
                        if let Event::WallpaperListChanged(l) = &e {
                            wall_tx.send_replace(l.clone());
                        }
                        if let Event::WeatherForecastChanged(f) = &e {
                            weather_tx.send_replace(f.clone());
                        }
                        if let Some(f) = &mut fresh {
                            f.state.apply(&e);
                            match &e {
                                Event::HistoryChanged(_) => f.history = true,
                                Event::WallpaperListChanged(_) => f.wallpapers = true,
                                Event::WeatherForecastChanged(_) => f.weather = true,
                                _ => {}
                            }
                        }
                        let opened = !snap.ready && wanted.see(&e);
                        if opened {
                            snap.ready = true;
                            crate::startup::mark("first state ready");
                        }
                        let changed = snap.state.apply(&e);
                        if changed {
                            crate::startup::first_event(&mut seen, &e);
                        }
                        if changed || opened {
                            tx.send_replace(snap.clone());
                        }
                    }
                    Err(spectra_core::rt::sync::broadcast::error::RecvError::Lagged(n)) => {
                        eprintln!("spectra: server lagged, skipped {n} events");
                    }
                    Err(spectra_core::rt::sync::broadcast::error::RecvError::Closed) => return Ok(()),
                },
                () = &mut deadline, if !snap.ready => {
                    snap.ready = true;
                    crate::startup::mark("first state ready (gate deadline)");
                    tx.send_replace(snap.clone());
                }
                () = &mut settled, if fresh.is_some() => {
                    let f = fresh.take().expect("guarded");
                    if !f.history {
                        hist_tx.send_if_modified(|h| h.take().is_some());
                    }
                    if !f.wallpapers {
                        wall_tx.send_if_modified(reset);
                    }
                    if !f.weather {
                        weather_tx.send_if_modified(reset);
                    }
                    if snap.state != f.state {
                        snap.state = f.state;
                        tx.send_replace(snap.clone());
                    }
                }
                conn = listener.accept() => match conn {
                    Ok((stream, _)) => {
                        spectra_core::rt::spawn(client(
                            stream,
                            bus.clone(),
                            router.connect(),
                            state_rx.clone(),
                            Feeds {
                                hist_rx: hist_rx.clone(),
                                launcher_rx: launcher_rx.clone(),
                                wall_rx: wall_rx.clone(),
                                weather_rx: weather_rx.clone(),
                            },
                        ));
                    }
                    Err(e) => {
                        eprintln!("spectra: accept failed: {e}");
                        spectra_core::rt::time::sleep(std::time::Duration::from_millis(100)).await;
                    }
                },
            }
        }
    }
}

/// What a client reads besides the state: replies and side channels.
struct Feeds {
    hist_rx: watch::Receiver<Option<Arc<Vec<Notif>>>>,
    launcher_rx: watch::Receiver<Arc<LauncherInfo>>,
    wall_rx: watch::Receiver<Arc<WallpaperList>>,
    weather_rx: watch::Receiver<Arc<WeatherForecast>>,
}

/// Aborts its task when dropped.
struct Aborts(spectra_core::rt::JoinHandle<()>);

impl Drop for Aborts {
    fn drop(&mut self) {
        self.0.abort();
    }
}

async fn client(
    stream: UnixStream,
    bus: Bus,
    router: spectra_router::Conn,
    mut state_rx: watch::Receiver<Snap>,
    feeds: Feeds,
) {
    let Feeds {
        hist_rx,
        launcher_rx,
        mut wall_rx,
        mut weather_rx,
    } = feeds;
    wall_rx.mark_unchanged();
    weather_rx.mark_unchanged();
    let (r, mut w) = (stream.clone(), stream);
    let (err_tx, mut err_rx) = spectra_core::rt::sync::mpsc::unbounded_channel::<ServerMsg>();
    // v2 (196): the reader hands v2 lines to the router; once the client
    // says `router`, it gets no v1 pushes.
    let router = Arc::new(router);
    let v2_only = Arc::new(std::sync::atomic::AtomicBool::new(false));
    let only = || v2_only.load(std::sync::atomic::Ordering::Relaxed);

    let reader = spectra_core::rt::spawn(dispatch::read(
        r,
        bus,
        err_tx,
        dispatch::V2 {
            router: router.clone(),
            only: v2_only.clone(),
        },
        launcher_rx,
        hist_rx,
    ));

    let hello = line(&ServerMsg::Hello {
        version: PROTOCOL_VERSION,
    });
    // Hello at once; the first state once the daemon's is ready.
    let first = async {
        w.write_all(hello.as_bytes()).await.ok()?;
        let s = state_rx.wait_for(|s| s.ready).await.ok()?.clone();
        if !only() {
            w.write_all(line(&ServerMsg::State(s.state)).as_bytes())
                .await
                .ok()?;
        }
        Some(s.generation)
    };
    if let Some(mut generation) = first.await {
        crate::startup::mark("client: first state sent");
        loop {
            let out = spectra_core::select! {
                c = state_rx.changed() => {
                    if c.is_err() { break; }
                    let s = state_rx.borrow_and_update().clone();
                    if only() { continue; }
                    let state = line(&ServerMsg::State(s.state));
                    if s.generation != generation {
                        // A config reload: hello again, then the state.
                        generation = s.generation;
                        format!("{hello}{state}")
                    } else {
                        state
                    }
                }
                c = wall_rx.changed() => {
                    if c.is_err() { break; }
                    let list = (**wall_rx.borrow_and_update()).clone();
                    if only() { continue; }
                    line(&ServerMsg::Wallpapers(list))
                }
                c = weather_rx.changed() => {
                    if c.is_err() { break; }
                    let f = (**weather_rx.borrow_and_update()).clone();
                    if only() { continue; }
                    line(&ServerMsg::Weather(f))
                }
                m = router.next() => match m {
                    Some(out) => {
                        let mut s = serde_json::to_string(&out).expect("serializable");
                        s.push('\n');
                        s
                    }
                    None => break,
                },
                m = err_rx.recv() => match m {
                    // Reply with the list as it is now, so it can't land
                    // after (and undo) a newer push.
                    Some(ServerMsg::Wallpapers(_)) => {
                        let list = (**wall_rx.borrow_and_update()).clone();
                        line(&ServerMsg::Wallpapers(list))
                    }
                    Some(ServerMsg::Weather(_)) => {
                        let f = (**weather_rx.borrow_and_update()).clone();
                        line(&ServerMsg::Weather(f))
                    }
                    Some(msg) => line(&msg),
                    None => break, // reader ended: client closed
                },
            };
            if w.write_all(out.as_bytes()).await.is_err() {
                break;
            }
        }
    }
    // A client that wrote and left (`spectra settings`) fails the next push
    // before its lines may have been read: the reader drains them to the
    // end of the stream first.
    let mut reader = reader;
    if spectra_core::rt::time::timeout(DRAIN, &mut reader)
        .await
        .is_err()
    {
        reader.abort();
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::Mutex;

    static ENV: Mutex<()> = Mutex::new(());

    // SAFETY (all env mutation below): serialized by ENV; no other test in
    // this crate's lib unit tests touches these variables.
    #[test]
    fn explicit_socket_wins() {
        let _g = ENV.lock().unwrap_or_else(|e| e.into_inner());
        unsafe {
            std::env::set_var("SPECTRA_SOCKET", "/x/y.sock");
            std::env::remove_var("XDG_RUNTIME_DIR");
        }
        assert_eq!(socket_path().unwrap(), PathBuf::from("/x/y.sock"));
    }

    #[test]
    fn runtime_dir_default() {
        let _g = ENV.lock().unwrap_or_else(|e| e.into_inner());
        unsafe {
            std::env::remove_var("SPECTRA_SOCKET");
            std::env::set_var("XDG_RUNTIME_DIR", "/run/user/1");
        }
        assert_eq!(
            socket_path().unwrap(),
            PathBuf::from("/run/user/1/spectra.sock")
        );
    }

    #[test]
    fn no_fallback_without_runtime_dir() {
        let _g = ENV.lock().unwrap_or_else(|e| e.into_inner());
        unsafe {
            std::env::remove_var("SPECTRA_SOCKET");
            std::env::remove_var("XDG_RUNTIME_DIR");
        }
        assert_eq!(
            socket_path().unwrap_err().to_string(),
            "XDG_RUNTIME_DIR is unset; set SPECTRA_SOCKET"
        );
    }
}

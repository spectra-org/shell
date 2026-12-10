pub mod feature;
pub use feature::HyprlandFeature;

pub mod binds;
mod cast;
pub mod focus;
pub mod fullscreen;
pub mod ipc;
pub mod lid;
pub mod parse;

use std::path::PathBuf;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{CaptureMonitor, Snapshot};
use spectra_core::rt::io::{AsyncBufReadExt, BufReader};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc::{UnboundedReceiver, UnboundedSender, unbounded_channel};
use spectra_core::rt::time::{Instant, timeout_at};

const COALESCE: Duration = Duration::from_millis(50);
/// Upper bound on how long a burst of events may delay a refresh.
const MAX_BURST: Duration = Duration::from_millis(250);

#[derive(Clone, Debug, Default)]
pub struct Config {
    pub lid: lid::LidConfig,
}

/// Asks Hyprland for the monitors right now (focus, refresh rate, scale),
/// for the recorder and monitor capture.
pub async fn capture_monitors() -> anyhow::Result<Vec<CaptureMonitor>> {
    parse::capture_monitors_from(&ipc::request("j/monitors").await?)
}

async fn fetch(dir: &std::path::Path) -> anyhow::Result<Snapshot> {
    let monitors = ipc::request_at(dir, "j/monitors").await?;
    let clients = ipc::request_at(dir, "j/clients").await?;
    parse::snapshot(&monitors, &clients)
}

/// Publishes the initial snapshot, then a `WindowsChanged` whenever the
/// Hyprland event stream causes the snapshot to change. Bursts of events are
/// coalesced into one refresh (at most 250 ms after the first event of a burst);
/// window title events are ignored.
///
/// Error contract: failure of the initial fetch is fatal (`Err`). Afterwards a
/// failed fetch is logged and the loop continues; only an event-socket EOF or
/// read error returns `Err`.
///
/// It also listens for `Dpms` and `FocusApp` events and dispatches them
/// (see `dispatch_loop`).
pub fn run(bus: Bus, cfg: Config) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let dir = ipc::socket_dir();
    let rx = bus.subscribe();
    async move { run_at(dir?, bus, rx, cfg).await }
}

/// Window share lines and config reloads for `cast_loop`; titles stay in this crate.
type Casts = UnboundedSender<cast::Msg>;

async fn run_at(dir: PathBuf, bus: Bus, rx: Receiver<Event>, cfg: Config) -> anyhow::Result<()> {
    let (casts, cast_rx) = unbounded_channel();
    spectra_core::select! {
        r = windows_loop(&dir, &bus, &casts) => r,
        () = cast_loop(&dir, cast_rx, &bus) => unreachable!(),
        () = dispatch_loop(&dir, rx, &bus, &cfg.lid) => unreachable!(),
    }
}

/// Focuses a notification's app window: matched against the clients
/// right now, nothing dispatched when none matches.
async fn focus_app(dir: &std::path::Path, req: &spectra_core::model::FocusRequest) {
    let plan = async {
        let clients = ipc::request_at(dir, "j/clients").await?;
        let active = ipc::request_at(dir, "j/activeworkspace").await?;
        focus::plan(req, &clients, &active)
    };
    let cmds = match plan.await {
        Ok(c) => c,
        Err(e) => {
            eprintln!("spectra-hyprland: focus failed: {e:#}");
            return;
        }
    };
    for cmd in cmds {
        match ipc::request_at(dir, &cmd).await {
            Ok(r) if r.trim() == "ok" => {}
            Ok(r) => eprintln!("spectra-hyprland: focus: {}", r.trim()),
            Err(e) => eprintln!("spectra-hyprland: focus failed: {e:#}"),
        }
    }
}

/// The bound `spectra:*` globals; `None` (logged) when `j/binds` fails.
async fn read_binds(dir: &std::path::Path) -> Option<spectra_core::model::BoundGlobals> {
    let r = async { binds::bound_globals(&ipc::request_at(dir, "j/binds").await?) };
    r.await
        .inspect_err(|e| eprintln!("spectra-hyprland: binds: {e:#}"))
        .ok()
}

/// The lid closed: its plan from the monitors and workspaces right now.
async fn lid_plan(
    dir: &std::path::Path,
    cfg: &lid::LidConfig,
    lid: &mut lid::Lid,
) -> anyhow::Result<Vec<lid::Step>> {
    let monitors = ipc::request_at(dir, "j/monitors").await?;
    let workspaces = ipc::request_at(dir, "j/workspaces").await?;
    lid::closed(cfg, lid, &monitors, &workspaces)
}

/// Carries out a plan (the lid's, a layout's moves) in order; a failed
/// request is logged.
async fn run_steps(dir: &std::path::Path, bus: &Bus, steps: Vec<lid::Step>) {
    for s in steps {
        match s {
            lid::Step::Lock => bus.publish(Event::LockRequest),
            lid::Step::Request(cmd) => match ipc::request_at(dir, &cmd).await {
                Ok(r) if r.trim() == "ok" => {}
                Ok(r) => eprintln!("spectra-hyprland: {cmd}: {}", r.trim()),
                Err(e) => eprintln!("spectra-hyprland: {cmd}: {e:#}"),
            },
        }
    }
}

/// Sends `Event::Dpms`, `Event::FocusApp`, `Event::MoveWorkspaces` and the
/// lid's plans to Hyprland, and answers `Event::BindsQuery` (read-only
/// `j/binds`). A non-`ok` reply or a request error is logged and never ends
/// the module. Never returns.
async fn dispatch_loop(
    dir: &std::path::Path,
    mut rx: Receiver<Event>,
    bus: &Bus,
    lid_cfg: &lid::LidConfig,
) {
    let mut lid = lid::Lid::default();
    loop {
        match rx.recv().await {
            Ok(Event::BindsQuery) => bus.publish(Event::BoundGlobals(read_binds(dir).await)),
            Ok(Event::LidChanged(closed)) => {
                let steps = if closed {
                    match lid_plan(dir, lid_cfg, &mut lid).await {
                        Ok(s) => s,
                        Err(e) => {
                            eprintln!("spectra-hyprland: lid: {e:#}");
                            Vec::new()
                        }
                    }
                } else {
                    lid::opened(&mut lid)
                };
                run_steps(dir, bus, steps).await;
            }
            Ok(Event::WindowsChanged(snap)) => {
                let names: Vec<String> = snap.monitors.iter().map(|m| m.name.clone()).collect();
                run_steps(dir, bus, lid::monitors(lid_cfg, &mut lid, &names)).await;
            }
            Ok(Event::MoveWorkspaces(moves)) => {
                let steps = moves
                    .iter()
                    .map(|m| lid::Step::Request(lid::move_workspace(m.workspace, &m.monitor)))
                    .collect();
                run_steps(dir, bus, steps).await;
            }
            Ok(Event::FocusApp(req)) => focus_app(dir, &req).await,
            Ok(Event::Dpms(on)) => {
                let action = if on { "on" } else { "off" };
                let cmd = format!("dispatch hl.dsp.dpms({{ action = \"{action}\" }})");
                match ipc::request_at(dir, &cmd).await {
                    Ok(r) if r.trim() == "ok" => {}
                    Ok(r) => eprintln!("spectra-hyprland: dpms {action}: {}", r.trim()),
                    Err(e) => eprintln!("spectra-hyprland: dpms {action} failed: {e:#}"),
                }
            }
            Ok(_) => {}
            Err(RecvError::Lagged(n)) => eprintln!("spectra-hyprland: bus lagged by {n} events"),
            Err(RecvError::Closed) => std::future::pending().await,
        }
    }
}

async fn windows_loop(dir: &std::path::Path, bus: &Bus, casts: &Casts) -> anyhow::Result<()> {
    let stream = UnixStream::connect(dir.join(".socket2.sock")).await?;
    fullscreen::mark_live();
    let mut events = BufReader::new(stream);
    // Holds a partially read line across timeouts; cleared after each full line.
    let mut buf = Vec::new();

    let mut last = fetch(dir).await?;
    bus.publish(Event::WindowsChanged(last.clone()));

    loop {
        // Wait for the first relevant event of a burst.
        while !next_relevant(&mut events, &mut buf, bus, casts).await? {}
        // Coalesce until COALESCE of quiet, but never longer than MAX_BURST.
        let hard = Instant::now() + MAX_BURST;
        let mut quiet = Instant::now() + COALESCE;
        loop {
            match timeout_at(
                quiet.min(hard),
                next_relevant(&mut events, &mut buf, bus, casts),
            )
            .await
            {
                Err(_) => break,
                Ok(Ok(true)) => quiet = Instant::now() + COALESCE,
                Ok(Ok(false)) => {}
                Ok(Err(e)) => return Err(e),
            }
        }
        match fetch(dir).await {
            Ok(snap) if snap != last => {
                bus.publish(Event::WindowsChanged(snap.clone()));
                last = snap;
            }
            Ok(_) => {}
            Err(e) => eprintln!("spectra-hyprland: refresh failed: {e:#}"),
        }
    }
}

/// Window shares: finds each share's window by its title in
/// `j/clients` and publishes the address only (never the title), then the
/// window's corners and border (again after `configreloaded`). In
/// order; a failed request publishes the share without an address. Never
/// returns.
async fn cast_loop(dir: &std::path::Path, mut rx: UnboundedReceiver<cast::Msg>, bus: &Bus) {
    let mut windows = cast::Windows::default();
    let mut shared: std::collections::BTreeSet<String> = Default::default();
    while let Some(msg) = rx.recv().await {
        match msg {
            cast::Msg::Window { on, title } => {
                let clients = if windows.needs_clients(on, &title) {
                    ipc::request_at(dir, "j/clients").await.ok()
                } else {
                    None
                };
                let address = windows.resolve(on, &title, || clients);
                cast::debug(&format!(
                    "window {} -> {address:?}",
                    if on { "start" } else { "stop" }
                ));
                bus.publish(cast::Windows::event(on, address.clone()));
                match (on, address) {
                    (true, Some(a)) => {
                        publish_look(dir, bus, &a).await;
                        shared.insert(a);
                    }
                    (false, Some(a)) => {
                        shared.remove(&a);
                    }
                    _ => {}
                }
            }
            cast::Msg::Reload => {
                for a in &shared {
                    publish_look(dir, bus, a).await;
                }
            }
        }
    }
    std::future::pending().await
}

async fn publish_look(dir: &std::path::Path, bus: &Bus, address: &str) {
    let mut replies: [String; 3] = Default::default();
    for (i, req) in cast::look_requests(address).iter().enumerate() {
        replies[i] = ipc::request_at(dir, req).await.unwrap_or_default();
    }
    if let Some(look) = cast::look(&replies) {
        bus.publish(Event::ShareWindowLook {
            address: address.to_string(),
            look,
        });
    }
}

/// Reads one event line (bytes; titles may be invalid UTF-8). Returns whether
/// it can change the snapshot (`screencastv2` lines are published on `bus`
/// and report `false`; window shares go to `casts` for their address).
/// Errors on EOF. Cancel-safe: a partial line stays in `buf`.
async fn next_relevant(
    r: &mut BufReader<UnixStream>,
    buf: &mut Vec<u8>,
    bus: &Bus,
    casts: &Casts,
) -> anyhow::Result<bool> {
    if r.read_until(b'\n', buf).await? == 0 {
        anyhow::bail!("Hyprland event socket closed");
    }
    // The event's name only, never its data (titles stay here, 009).
    spectra_core::rt::wakes::count_with(|| {
        let name = buf.split(|b| *b == b'>').next().unwrap_or_default();
        format!("hyprland {}", String::from_utf8_lossy(name))
    });
    // Screencast lines publish at once and never trigger or extend a refresh.
    // (No await below, so this stays cancel-safe.)
    if let Some(line) = cast::parse(buf) {
        match line {
            cast::Line::Plain(ev) => {
                cast::debug(&format!("{ev:?}"));
                bus.publish(*ev)
            }
            cast::Line::Window { on, title } => {
                // Unbounded: never waits. The receiver lives as long as we do.
                let _ = casts.send(cast::Msg::Window { on, title });
            }
        }
        buf.clear();
        return Ok(false);
    }
    let name = buf.split(|b| *b == b'>').next().unwrap_or_default();
    if name == b"configreloaded" {
        let _ = casts.send(cast::Msg::Reload);
    }
    if name == b"activewindow" {
        bus.publish(Event::FocusChanged(focused_class(buf)));
    }
    let relevant = !matches!(
        name,
        b"windowtitle" | b"windowtitlev2" | b"screencast" | b"screencastv2"
    );
    buf.clear();
    Ok(relevant)
}

/// `activewindow>>CLASS,TITLE`: the class only; the title stays here (009).
fn focused_class(line: &[u8]) -> Option<String> {
    let rest = line
        .split_at(line.windows(2).position(|w| w == b">>")? + 2)
        .1;
    let class = rest.split(|b| *b == b',').next().unwrap_or_default();
    let class = String::from_utf8_lossy(class).trim().to_string();
    (!class.is_empty()).then_some(class)
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::CastKind;

    #[test]
    fn focus_keeps_the_class_only() {
        assert_eq!(
            focused_class(b"activewindow>>zoom,Meeting with Bob\n"),
            Some("zoom".into())
        );
        assert_eq!(focused_class(b"activewindow>>,\n"), None);
        assert_eq!(
            focused_class(b"activewindow>>kitty,\xff\n"),
            Some("kitty".into())
        );
    }
    use spectra_core::rt::io::{AsyncReadExt, AsyncWriteExt};
    use spectra_core::rt::net::{UnixListener, UnixStream};
    use spectra_core::rt::sync::broadcast::Receiver;
    use spectra_core::rt::time::timeout;
    use std::sync::Arc;
    use std::sync::Mutex;
    use std::sync::atomic::{AtomicUsize, Ordering};

    const MON: &str = include_str!("../tests/fixtures/monitors.json");
    const CLI: &str = include_str!("../tests/fixtures/clients.json");

    struct Fake {
        dir: tempfile::TempDir,
        monitors_reqs: Arc<AtomicUsize>,
        clients: Arc<Mutex<Vec<u8>>>,
        /// 1-based index of the j/monitors request that gets garbage.
        garbage_on: Arc<AtomicUsize>,
        events: UnixListener,
        /// Every command the request socket received, in order.
        cmds: Arc<Mutex<Vec<String>>>,
        /// Replaces `j/monitors` when set (a laptop's screens).
        monitors: Arc<Mutex<Option<Vec<u8>>>>,
    }

    fn fake() -> Fake {
        let dir = tempfile::tempdir().unwrap();
        let req = UnixListener::bind(dir.path().join(".socket.sock")).unwrap();
        let events = UnixListener::bind(dir.path().join(".socket2.sock")).unwrap();
        let monitors_reqs = Arc::new(AtomicUsize::new(0));
        let clients = Arc::new(Mutex::new(CLI.as_bytes().to_vec()));
        let garbage_on = Arc::new(AtomicUsize::new(0));
        let cmds = Arc::new(Mutex::new(Vec::new()));
        let monitors = Arc::new(Mutex::new(None::<Vec<u8>>));
        let mons = monitors.clone();
        let (n, c, g, log) = (
            monitors_reqs.clone(),
            clients.clone(),
            garbage_on.clone(),
            cmds.clone(),
        );
        spectra_core::rt::spawn(async move {
            loop {
                let (mut s, _) = req.accept().await.unwrap();
                let (n, c, g, log) = (n.clone(), c.clone(), g.clone(), log.clone());
                let mons = mons.clone();
                spectra_core::rt::spawn(async move {
                    let mut buf = [0u8; 256];
                    let len = s.read(&mut buf).await.unwrap();
                    log.lock()
                        .unwrap()
                        .push(String::from_utf8_lossy(&buf[..len]).into_owned());
                    let reply: Vec<u8> = match &buf[..len] {
                        b"dispatch hl.dsp.dpms({ action = \"off\" })" => b"ok".to_vec(),
                        b"dispatch hl.dsp.dpms({ action = \"on\" })" => b"err".to_vec(),
                        b"j/workspaces" => {
                            br#"[{"id":3,"monitor":"eDP-1"},{"id":1,"monitor":"DP-1"}]"#.to_vec()
                        }
                        b"j/monitors" if mons.lock().unwrap().is_some() => {
                            mons.lock().unwrap().clone().unwrap()
                        }
                        b"j/activeworkspace" => br#"{"id":1,"name":"1"}"#.to_vec(),
                        b"j/binds" => br#"[{"dispatcher":"HL.Dispatcher(global)","arg":"6","description":"spectra:lock"},{"dispatcher":"HL.Dispatcher(global)","arg":"9","description":""}]"#.to_vec(),
                        b"j/monitors" => {
                            let i = n.fetch_add(1, Ordering::SeqCst) + 1;
                            if i == g.load(Ordering::SeqCst) {
                                b"garbage".to_vec()
                            } else {
                                MON.as_bytes().to_vec()
                            }
                        }
                        _ => c.lock().unwrap().clone(),
                    };
                    let _ = s.write_all(&reply).await;
                });
            }
        });
        Fake {
            dir,
            monitors_reqs,
            clients,
            garbage_on,
            events,
            cmds,
            monitors,
        }
    }

    async fn start(
        f: &Fake,
    ) -> (
        Receiver<Event>,
        spectra_core::rt::JoinHandle<anyhow::Result<()>>,
        UnixStream,
    ) {
        let bus = Bus::new();
        let rx = bus.subscribe();
        let h = spectra_core::rt::spawn(run_at(
            f.dir.path().to_path_buf(),
            bus.clone(),
            bus.subscribe(),
            Config::default(),
        ));
        let (ev, _) = f.events.accept().await.unwrap();
        // Writer side of the event socket.
        (rx, h, ev)
    }

    async fn next(rx: &mut Receiver<Event>) -> Option<Event> {
        timeout(Duration::from_millis(300), rx.recv())
            .await
            .ok()?
            .ok()
    }

    async fn settle() {
        spectra_core::rt::time::sleep(Duration::from_millis(300)).await;
    }

    #[spectra_core::rt::test]
    async fn publishes_initial_snapshot() {
        let f = fake();
        let (mut rx, _h, _ev) = start(&f).await;
        match next(&mut rx).await {
            Some(Event::WindowsChanged(s)) => assert_eq!(s.windows.len(), 3),
            other => panic!("unexpected {other:?}"),
        }
    }

    #[spectra_core::rt::test]
    async fn burst_triggers_single_refresh() {
        let f = fake();
        let (mut rx, _h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        *f.clients.lock().unwrap() = b"[]".to_vec();
        ev.write_all(
            b"openwindow>>a\nopenwindow>>b\nopenwindow>>c\nopenwindow>>d\nopenwindow>>e\n",
        )
        .await
        .unwrap();
        assert!(
            matches!(next(&mut rx).await, Some(Event::WindowsChanged(s)) if s.windows.is_empty())
        );
        settle().await;
        assert!(next(&mut rx).await.is_none());
        assert_eq!(f.monitors_reqs.load(Ordering::SeqCst), 2);
    }

    #[spectra_core::rt::test]
    async fn unchanged_snapshot_not_published() {
        let f = fake();
        let (mut rx, _h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        ev.write_all(b"focusedmon>>x\n").await.unwrap();
        settle().await;
        assert_eq!(f.monitors_reqs.load(Ordering::SeqCst), 2);
        assert!(next(&mut rx).await.is_none());
    }

    #[spectra_core::rt::test]
    async fn event_socket_close_is_err() {
        let f = fake();
        let (mut rx, h, ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        drop(ev);
        assert!(h.await.unwrap().is_err());
    }

    #[spectra_core::rt::test]
    async fn failed_refresh_is_survived() {
        let f = fake();
        f.garbage_on.store(2, Ordering::SeqCst);
        let (mut rx, h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        *f.clients.lock().unwrap() = b"[]".to_vec();
        ev.write_all(b"openwindow>>a\n").await.unwrap();
        settle().await; // refresh 2 got garbage
        assert!(!h.is_finished());
        ev.write_all(b"openwindow>>b\n").await.unwrap();
        assert!(
            matches!(next(&mut rx).await, Some(Event::WindowsChanged(s)) if s.windows.is_empty())
        );
    }

    #[spectra_core::rt::test]
    async fn initial_fetch_failure_is_fatal() {
        let f = fake();
        f.garbage_on.store(1, Ordering::SeqCst);
        let (_rx, h, _ev) = start(&f).await;
        assert!(h.await.unwrap().is_err());
    }

    #[spectra_core::rt::test]
    async fn invalid_utf8_event_line_is_survived() {
        let f = fake();
        let (mut rx, h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        *f.clients.lock().unwrap() = b"[]".to_vec();
        ev.write_all(b"openwindow>>\xff\xfe title\n").await.unwrap();
        assert!(
            matches!(next(&mut rx).await, Some(Event::WindowsChanged(s)) if s.windows.is_empty())
        );
        assert!(!h.is_finished());
    }

    #[spectra_core::rt::test]
    async fn invalid_utf8_reply_still_parses() {
        let f = fake();
        let mut bad = CLI.as_bytes().to_vec();
        let at = bad.windows(5).position(|w| w == b"kitty").unwrap();
        bad[at + 2] = 0xff;
        *f.clients.lock().unwrap() = bad;
        let (mut rx, _h, _ev) = start(&f).await;
        match next(&mut rx).await {
            Some(Event::WindowsChanged(s)) => assert_eq!(s.windows.len(), 3),
            other => panic!("unexpected {other:?}"),
        }
    }

    #[spectra_core::rt::test]
    async fn continuous_events_cannot_starve_refresh() {
        let f = fake();
        let (mut rx, _h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        for _ in 0..50 {
            ev.write_all(b"openwindow>>a\n").await.unwrap();
            spectra_core::rt::time::sleep(Duration::from_millis(20)).await;
        }
        // initial fetch + at least 3 refreshes
        assert!(f.monitors_reqs.load(Ordering::SeqCst) >= 4);
    }

    #[spectra_core::rt::test]
    async fn title_only_burst_does_not_refresh() {
        let f = fake();
        let (mut rx, _h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        ev.write_all(b"windowtitle>>1\nwindowtitlev2>>1,x\nwindowtitle>>2\n")
            .await
            .unwrap();
        settle().await;
        assert_eq!(f.monitors_reqs.load(Ordering::SeqCst), 1);
    }

    #[spectra_core::rt::test]
    async fn screencast_line_published() {
        let f = fake();
        let (mut rx, _h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        ev.write_all(b"screencastv2>>1,monitor,DP-1\n")
            .await
            .unwrap();
        match next(&mut rx).await {
            Some(Event::Screencast {
                on, kind, monitor, ..
            }) => {
                assert!(on);
                assert_eq!(kind, CastKind::Monitor);
                assert_eq!(monitor.as_deref(), Some("DP-1"));
            }
            other => panic!("unexpected {other:?}"),
        }
    }

    #[spectra_core::rt::test]
    async fn window_share_publishes_address_not_title() {
        let f = fake();
        *f.clients.lock().unwrap() =
            br#"[{"class":"kitty","pid":1,"address":"0xabc","title":"secret notes","mapped":true,"hidden":false,"workspace":{"id":1,"name":"1"},"monitor":0}]"#
                .to_vec();
        let (mut rx, _h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        ev.write_all(b"screencastv2>>1,window,secret notes\n")
            .await
            .unwrap();
        let got = loop {
            match next(&mut rx).await {
                Some(e @ Event::Screencast { .. }) => break e,
                Some(_) => {}
                None => panic!("no screencast event"),
            }
        };
        assert!(!format!("{got:?}").contains("secret"));
        match got {
            Event::Screencast {
                on, kind, window, ..
            } => {
                assert!(on);
                assert_eq!(kind, CastKind::Window);
                assert_eq!(window.as_deref(), Some("0xabc"));
            }
            _ => unreachable!(),
        }
    }

    #[spectra_core::rt::test]
    async fn screencast_does_not_refresh() {
        let f = fake();
        let (mut rx, _h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        ev.write_all(b"screencast>>1,0\nscreencastv2>>1,window,t\nscreencastv2>>0,window,t\n")
            .await
            .unwrap();
        settle().await;
        assert_eq!(f.monitors_reqs.load(Ordering::SeqCst), 1);
    }

    #[spectra_core::rt::test]
    async fn dpms_dispatch_sent() {
        let f = fake();
        let bus = Bus::new();
        let h = spectra_core::rt::spawn(run_at(
            f.dir.path().to_path_buf(),
            bus.clone(),
            bus.subscribe(),
            Config::default(),
        ));
        let (_ev, _) = f.events.accept().await.unwrap();
        settle().await;
        bus.publish(Event::Dpms(false));
        settle().await;
        assert_eq!(
            f.cmds.lock().unwrap().last().map(String::as_str),
            Some("dispatch hl.dsp.dpms({ action = \"off\" })")
        );
        // A non-ok reply is logged; the module keeps running and dispatches on.
        bus.publish(Event::Dpms(true));
        settle().await;
        assert_eq!(
            f.cmds.lock().unwrap().last().map(String::as_str),
            Some("dispatch hl.dsp.dpms({ action = \"on\" })")
        );
        assert!(!h.is_finished());
    }

    /// The lid on a docked laptop: the panel's workspace moves, the panel goes
    /// off, and comes back when the lid opens; closed alone it locks.
    #[spectra_core::rt::test]
    async fn lid_turns_the_panel_off_and_on() {
        let f = fake();
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let h = spectra_core::rt::spawn(run_at(
            f.dir.path().to_path_buf(),
            bus.clone(),
            bus.subscribe(),
            Config::default(),
        ));
        let (_ev, _) = f.events.accept().await.unwrap();
        settle().await;
        *f.monitors.lock().unwrap() =
            Some(br#"[{"name":"eDP-1","focused":true},{"name":"DP-1","focused":false}]"#.to_vec());
        f.cmds.lock().unwrap().clear();
        bus.publish(Event::LidChanged(true));
        settle().await;
        bus.publish(Event::LidChanged(false));
        settle().await;
        let sent: Vec<String> = f
            .cmds
            .lock()
            .unwrap()
            .iter()
            .filter(|c| !c.starts_with("j/"))
            .cloned()
            .collect();
        assert_eq!(
            sent,
            [
                r#"dispatch hl.dsp.workspace.move({ workspace = "3", monitor = "DP-1" })"#,
                r#"eval hl.monitor({ output = "eDP-1", disabled = true })"#,
                r#"eval hl.monitor({ output = "eDP-1", disabled = false })"#,
            ]
        );
        *f.monitors.lock().unwrap() = Some(br#"[{"name":"eDP-1","focused":true}]"#.to_vec());
        while next(&mut rx).await.is_some() {}
        bus.publish(Event::LidChanged(true));
        let mut locked = false;
        while let Some(e) = next(&mut rx).await {
            locked |= matches!(e, Event::LockRequest);
        }
        assert!(locked);
        assert!(!h.is_finished());
    }

    /// A restored dock layout: each workspace moved with a Lua dispatch.
    #[spectra_core::rt::test]
    async fn move_workspaces_dispatched() {
        use spectra_core::model::WorkspaceMove;
        let f = fake();
        let bus = Bus::new();
        let h = spectra_core::rt::spawn(run_at(
            f.dir.path().to_path_buf(),
            bus.clone(),
            bus.subscribe(),
            Config::default(),
        ));
        let (_ev, _) = f.events.accept().await.unwrap();
        settle().await;
        f.cmds.lock().unwrap().clear();
        bus.publish(Event::MoveWorkspaces(vec![
            WorkspaceMove {
                workspace: 1,
                monitor: "DP-3".into(),
            },
            WorkspaceMove {
                workspace: 2,
                monitor: "DP-3".into(),
            },
        ]));
        settle().await;
        let sent: Vec<String> = f.cmds.lock().unwrap().clone();
        assert_eq!(
            sent,
            [
                r#"dispatch hl.dsp.workspace.move({ workspace = "1", monitor = "DP-3" })"#,
                r#"dispatch hl.dsp.workspace.move({ workspace = "2", monitor = "DP-3" })"#,
            ]
        );
        assert!(!h.is_finished());
    }

    #[spectra_core::rt::test]
    async fn binds_query_is_answered_with_names_only() {
        let f = fake();
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let _h = spectra_core::rt::spawn(run_at(
            f.dir.path().to_path_buf(),
            bus.clone(),
            bus.subscribe(),
            Config::default(),
        ));
        let (_ev, _) = f.events.accept().await.unwrap();
        settle().await;
        bus.publish(Event::BindsQuery);
        let got = loop {
            match next(&mut rx).await {
                Some(Event::BoundGlobals(b)) => break b,
                Some(_) => continue,
                None => panic!("no answer"),
            }
        };
        let b = got.expect("read");
        assert_eq!(b.names, ["lock"]);
        assert_eq!(b.opaque, 1);
        assert!(f.cmds.lock().unwrap().iter().any(|c| c == "j/binds"));
    }

    /// A notification click: the sender's window by pid, moved to the
    /// active workspace with "bring", then focused; no match, no dispatch.
    #[spectra_core::rt::test]
    async fn focus_app_dispatched() {
        use spectra_core::model::{FocusHow, FocusRequest};
        let f = fake();
        let bus = Bus::new();
        let h = spectra_core::rt::spawn(run_at(
            f.dir.path().to_path_buf(),
            bus.clone(),
            bus.subscribe(),
            Config::default(),
        ));
        let (_ev, _) = f.events.accept().await.unwrap();
        settle().await;
        let dispatched = |f: &Fake| -> Vec<String> {
            f.cmds
                .lock()
                .unwrap()
                .iter()
                .filter(|c| c.starts_with("dispatch"))
                .cloned()
                .collect()
        };
        bus.publish(Event::FocusApp(FocusRequest {
            pid: Some(1003),
            classes: vec![],
            how: FocusHow::Bring,
        }));
        settle().await;
        assert_eq!(
            dispatched(&f),
            vec![
                "dispatch hl.dsp.window.move({ workspace = \"1\", follow = false, window = \"address:0x1003\" })",
                "dispatch hl.dsp.focus({ window = \"address:0x1003\" })",
            ]
        );
        f.cmds.lock().unwrap().clear();
        bus.publish(Event::FocusApp(FocusRequest {
            pid: None,
            classes: vec!["Kitty".into()],
            how: FocusHow::Switch,
        }));
        settle().await;
        assert_eq!(
            dispatched(&f),
            vec!["dispatch hl.dsp.focus({ window = \"address:0x1001\" })"]
        );
        f.cmds.lock().unwrap().clear();
        bus.publish(Event::FocusApp(FocusRequest {
            pid: None,
            classes: vec!["ghost".into(), "nothing".into()],
            how: FocusHow::Switch,
        }));
        settle().await;
        assert!(dispatched(&f).is_empty());
        assert!(!h.is_finished());
    }

    #[spectra_core::rt::test]
    async fn activewindow_still_refreshes() {
        let f = fake();
        let (mut rx, _h, mut ev) = start(&f).await;
        next(&mut rx).await.unwrap();
        ev.write_all(b"activewindow>>kitty,x\n").await.unwrap();
        settle().await;
        assert_eq!(f.monitors_reqs.load(Ordering::SeqCst), 2);
    }
}

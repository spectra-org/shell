//! A client's messages: requests get their reply on `replies`, which the
//! client's writer sends; every other message goes to the features as
//! `Event::Client`, and the feature that owns it acts.

use std::sync::Arc;
use std::time::Instant;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{
    BrightnessChange, FocusHow, FocusRequest, LauncherInfo, Notif, PluginCall, PluginOp, ReplyTo,
    SuperTapWhen, TapEvent, WallpaperList, WeatherForecast,
};
use spectra_core::protocol::{ClientMsg, ServerMsg};
use spectra_core::rt::io::{AsyncBufReadExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::sync::mpsc::UnboundedSender;
use spectra_core::rt::sync::watch;
use spectra_launcher::tap::Tap;

use super::game;

/// How long the lock waits for a keyring daemon (activated anew after a
/// crash, or still starting at login) before it runs PAM anyway.
/// How long the SUPER tap waits for Hyprland's fullscreen answer.
const TAP_ASK: std::time::Duration = std::time::Duration::from_millis(150);

const KEYRING_WAKE: std::time::Duration = std::time::Duration::from_secs(3);

/// Reads until the client closes or the writer is gone.
pub(super) async fn read(
    r: UnixStream,
    bus: Bus,
    replies: UnboundedSender<ServerMsg>,
    v2: V2,
    launcher: watch::Receiver<Arc<LauncherInfo>>,
    history: watch::Receiver<Option<Arc<Vec<Notif>>>>,
) {
    let mut lines = BufReader::new(r).lines();
    let mut tap = Tap::default();
    // The plugin streams this client opened: stopped when it goes.
    let mut streams: Vec<(String, u64)> = Vec::new();
    while let Ok(Some(l)) = lines.next_line().await {
        if l.trim().is_empty() {
            continue;
        }
        // `{"type":"<kind>",…}`: the kind only.
        spectra_core::rt::wakes::count_with(|| {
            format!("client {}", l.split('"').nth(3).unwrap_or("?"))
        });
        if spectra_router::wire::is_v2(&l) {
            v2.handle(&l, &replies);
            continue;
        }
        let reply = match serde_json::from_str::<ClientMsg>(&l) {
            Ok(ClientMsg::LauncherTap { event, fullscreen }) => {
                let cfg = launcher.borrow().super_tap;
                let now = Instant::now();
                let fullscreen = if event == TapEvent::Up && cfg.when == SuperTapWhen::NotFullscreen
                {
                    fullscreen_now(fullscreen).await
                } else {
                    fullscreen
                };
                tap.on(event, now, fullscreen, &cfg)
                    .then_some(ServerMsg::LauncherToggle)
            }
            Ok(m) => {
                if let ClientMsg::Plugin {
                    op: PluginOp::Stream,
                    name,
                    id: Some(id),
                    ..
                } = &m
                {
                    streams.push((name.clone(), *id));
                }
                handle(m, &bus, &replies, &launcher, &history).await
            }
            Err(e) => Some(ServerMsg::Error {
                message: format!("bad message: {e}"),
            }),
        };
        if let Some(reply) = reply
            && replies.send(reply).is_err()
        {
            break;
        }
    }
    for (name, id) in streams {
        bus.publish(Event::Client(ClientMsg::Plugin {
            op: PluginOp::Stop,
            name,
            row: None,
            slot: None,
            text: None,
            id: Some(id),
            argv: Vec::new(),
        }));
    }
}

/// The messages the daemon answers or checks itself; the rest go out as
/// `Event::Client`.
async fn handle(
    m: ClientMsg,
    bus: &Bus,
    replies: &UnboundedSender<ServerMsg>,
    launcher: &watch::Receiver<Arc<LauncherInfo>>,
    history: &watch::Receiver<Option<Arc<Vec<Notif>>>>,
) -> Option<ServerMsg> {
    if let Some(q) = game::query(&m) {
        return Some(game::ask(bus, q).await);
    }
    if let ClientMsg::RulesExplain = m {
        return Some(super::rules::explain(bus).await);
    }
    if let ClientMsg::PrivacyOverride { op, items, source } = m {
        return Some(super::rules::privacy(bus, op, items, source).await);
    }
    match m {
        // A QML plugin's command: its output goes to this client only.
        ClientMsg::Plugin {
            op: op @ (PluginOp::Run | PluginOp::Stream),
            name,
            id,
            argv,
            ..
        } => bus.publish(Event::PluginCall(PluginCall {
            name,
            id: id.unwrap_or(0),
            op,
            argv,
            reply: ReplyTo(Arc::new(replies.clone())),
        })),
        ClientMsg::FocusApp { pid, classes } => bus.publish(Event::FocusApp(FocusRequest {
            pid,
            classes,
            how: FocusHow::Switch,
        })),
        ClientMsg::Lock => bus.publish(Event::LockRequest),
        ClientMsg::Locked { locked } => bus.publish(Event::LockChanged(locked)),
        ClientMsg::ScreenshotOf { ref monitor } if monitor.is_empty() || monitor.len() > 64 => {}
        ClientMsg::OwnCapture {
            mut monitors,
            mut windows,
        } => {
            monitors.truncate(16);
            monitors.retain(|m| !m.is_empty() && m.len() <= 64);
            windows.truncate(64);
            windows.retain(|w| !w.is_empty() && w.len() <= 32);
            // Published before the reply, so the sharing module sees it
            // before any screencast the client starts afterwards.
            bus.publish(Event::OwnCapture { monitors, windows });
            return Some(ServerMsg::OwnCaptureOk);
        }
        ClientMsg::Brightness {
            monitor,
            value,
            step,
        } => match BrightnessChange::from_parts(value, step) {
            Ok(change) => bus.publish(Event::BrightnessSet { monitor, change }),
            Err(message) => return Some(ServerMsg::Error { message }),
        },
        ClientMsg::Calc { expr, force } => {
            let a = spectra_launcher::calc::answer(&expr, force);
            return Some(ServerMsg::Calc {
                expr,
                value: a.value,
                error: a.error,
            });
        }
        ClientMsg::KeyringWake => {
            // Off the read loop: the wake waits for a D-Bus activation.
            let tx = replies.clone();
            spectra_core::rt::spawn(async move {
                spectra_secret::wake(KEYRING_WAKE).await;
                let _ = tx.send(ServerMsg::KeyringReady);
            });
        }
        ClientMsg::KeyringCheck => {
            let tx = replies.clone();
            spectra_core::rt::spawn(async move {
                let locked = spectra_lock::keyring::locked(KEYRING_WAKE).await;
                let _ = tx.send(ServerMsg::KeyringState { locked });
            });
        }
        // Placeholders: the writer fills in the latest list and forecast.
        ClientMsg::Wallpapers => {
            bus.publish(Event::Client(m));
            return Some(ServerMsg::Wallpapers(WallpaperList::default()));
        }
        ClientMsg::Weather => return Some(ServerMsg::Weather(WeatherForecast::default())),
        ClientMsg::Launcher => {
            return Some(ServerMsg::Launcher((**launcher.borrow()).clone()));
        }
        ClientMsg::History => {
            let (items, serving) = match &*history.borrow() {
                Some(h) => (h.to_vec(), true),
                None => (Vec::new(), false),
            };
            return Some(ServerMsg::History { items, serving });
        }
        other => bus.publish(Event::Client(other)),
    }
    None
}

/// Hyprland's own answer for the SUPER tap's fullscreen rule; the shell's
/// `fullscreen` (Quickshell's per-workspace flag, which can stay set after a
/// fullscreen window closed) only when Hyprland doesn't answer in time.
async fn fullscreen_now(hint: bool) -> bool {
    match spectra_core::rt::time::timeout(TAP_ASK, spectra_hyprland::fullscreen::focused()).await {
        Ok(Ok(on)) => on,
        _ => hint,
    }
}

/// A connection's v2 side (196): its router link, and whether it asked
/// for v2 only.
pub(super) struct V2 {
    pub router: Arc<spectra_router::Conn>,
    pub only: Arc<std::sync::atomic::AtomicBool>,
}

impl V2 {
    fn handle(&self, line: &str, replies: &UnboundedSender<ServerMsg>) {
        match serde_json::from_str::<spectra_router::In>(line) {
            Ok(m) => {
                if m == spectra_router::In::Router {
                    self.only.store(true, std::sync::atomic::Ordering::Relaxed);
                }
                self.router.send(m);
            }
            Err(e) => {
                let _ = replies.send(ServerMsg::Error {
                    message: format!("bad message: {e}"),
                });
            }
        }
    }
}

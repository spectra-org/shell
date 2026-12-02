pub mod feature;
pub use feature::SharingFeature;

mod debug;
pub mod portal;
pub mod track;

use std::collections::HashMap;
use std::time::Duration;

use serde::Deserialize;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{
    CastKind, Exposure, Monitor, Roles, ShareIndicator, Sharing, WindowLook,
};
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::time::Instant;
use track::Raw;

#[derive(Deserialize, Debug, Clone)]
#[serde(default)]
pub struct Config {
    /// How long a share must be on before it shows (default 2s); 0 = at once.
    pub show_delay_ms: u64,
    /// How long all shares must be off before it hides (default 2s); bridges the picker
    /// preview flicker.
    pub hide_delay_ms: u64,
    /// `[sharing.indicator]`, published to the shell with its monitor list
    /// resolved to names.
    #[serde(skip)]
    pub indicator: ShareIndicator,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            show_delay_ms: 2000,
            hide_delay_ms: 2000,
            indicator: ShareIndicator::default(),
        }
    }
}

/// Publishes `SharingChanged`: shows after `show_delay_ms`, hides after
/// `hide_delay_ms`. While sharing, a changed share set or indicator publishes
/// at once. Starts with no state (there is no query), and has no timer unless
/// a debounce is pending.
pub fn run(bus: Bus, cfg: Config) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut st = State {
            bus,
            cfg,
            raw: Raw::default(),
            comms: None,
            monitors: None,
            roles: Roles::default(),
            indicator: None,
            published: None,
            deadline: None,
            hold: false,
            hold_deadline: None,
            exposure: Exposure::default(),
            exposure_published: Exposure::default(),
            own_until: HashMap::new(),
            own_casts: HashMap::new(),
            looks: HashMap::new(),
        };
        st.publish_indicator();
        loop {
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(ev) => st.on_event(ev),
                    Err(RecvError::Lagged(n)) => eprintln!("sharing: bus lagged, skipped {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
                _ = until(st.deadline) => st.on_deadline(),
                _ = until(st.hold_deadline) => st.release_hold(),
            }
        }
    }
}

/// Never resolves while there is no deadline.
async fn until(deadline: Option<Instant>) {
    match deadline {
        Some(d) => spectra_core::rt::time::sleep_until(d).await,
        None => std::future::pending().await,
    }
}

struct State {
    bus: Bus,
    cfg: Config,
    raw: Raw,
    /// Last `RolesChanged.comms`: the indicator monitor (`None` = every monitor).
    comms: Option<String>,
    /// Connected monitors and roles, to resolve the indicator's monitor list;
    /// `None` until the first snapshot (the list goes out as configured).
    monitors: Option<Vec<Monitor>>,
    roles: Roles,
    /// The indicator slice last published.
    indicator: Option<ShareIndicator>,
    published: Option<Sharing>,
    /// When the pending on/off flip becomes real; `None` if nothing pending.
    deadline: Option<Instant>,
    /// `ShareHold(true)` is out.
    hold: bool,
    /// When the hold releases (all shares off for `hide_delay_ms`); independent of `deadline`.
    hold_deadline: Option<Instant>,
    /// Sticky: grows with every share-on, clears only when the hold releases.
    exposure: Exposure,
    exposure_published: Exposure,
    /// Monitors spectra itself is about to copy (`OwnCapture`), until when.
    own_until: HashMap<String, Instant>,
    /// spectra' own screen copies still running, by kind and monitor.
    own_casts: HashMap<(bool, String), u32>,
    /// Shared windows' corners and borders by address.
    looks: HashMap<String, WindowLook>,
}

/// A window address as an own-capture key: lower case, no `0x`, marked
/// so it never meets a monitor name.
fn window_key(address: &str) -> String {
    let a = address.trim().to_ascii_lowercase();
    format!("window:{}", a.strip_prefix("0x").unwrap_or(&a))
}

/// How long after `OwnCapture` a monitor's new screencast counts as spectra'
/// own: the copy starts within milliseconds of the notice.
const OWN_WINDOW: Duration = Duration::from_secs(2);

impl State {
    fn on_event(&mut self, ev: Event) {
        match ev {
            Event::OwnCapture { monitors, windows } => {
                let until = Instant::now() + OWN_WINDOW;
                self.own_until.retain(|_, t| *t > Instant::now());
                for m in monitors {
                    self.own_until.insert(m, until);
                }
                for w in windows {
                    self.own_until.insert(window_key(&w), until);
                }
                return;
            }
            Event::Screencast {
                on,
                kind,
                monitor,
                workspace,
                window,
            } => {
                if self.is_own(on, kind, monitor.as_deref(), window.as_deref()) {
                    return;
                }
                let name = match kind {
                    CastKind::Workspace => workspace.as_deref(),
                    CastKind::Window => window.as_deref(),
                    _ => monitor.as_deref(),
                };
                self.raw.apply(on, kind, name);
                if on {
                    self.expose(kind, monitor.as_deref());
                }
                self.update_hold();
                self.publish_exposure();
                let state = if on { "start" } else { "stop" };
                debug::log(&format!("{state} {kind:?} {name:?}: {}", self.raw.debug()));
            }
            Event::ShareWindowLook { address, look } => {
                // Old windows' looks go once they are no longer shared.
                let shared = self.raw.detail().windows;
                self.looks.retain(|a, _| shared.contains(a));
                self.looks.insert(address, look);
            }
            Event::ShareStreams(n) => {
                self.raw.set_streams(Some(n));
                // A stream without a known target exposes everything (009
                // fail-safe), like a nameless share.
                if self.raw.unnamed_streams() {
                    self.exposure.all = true;
                }
                self.update_hold();
                self.publish_exposure();
                debug::log(&format!("streams {n}: {}", self.raw.debug()));
            }
            Event::RolesChanged(r) => {
                self.comms = r.comms.clone();
                self.roles = r;
                self.publish_indicator();
            }
            Event::WindowsChanged(snap) => {
                self.monitors = Some(snap.monitors);
                self.publish_indicator();
                return;
            }
            _ => return,
        }
        self.settle();
    }

    /// The indicator's settings with the monitor list resolved; only when
    /// they changed.
    fn publish_indicator(&mut self) {
        let next = match &self.monitors {
            Some(m) => self.cfg.indicator.resolved(m, &self.roles),
            None => self.cfg.indicator.clone(),
        };
        if self.indicator.as_ref() != Some(&next) {
            self.indicator = Some(next.clone());
            self.bus.publish(Event::slice(next));
        }
    }

    /// spectra' own screen copy (picker, monitor grab, the share picker's
    /// thumbnails) is not a share: a monitor or region cast that starts on a
    /// monitor named by a recent `OwnCapture`, or a window cast of a window it
    /// named (by address; a window Hyprland's title didn't pin down is never
    /// own), and its matching stop.
    fn is_own(
        &mut self,
        on: bool,
        kind: CastKind,
        monitor: Option<&str>,
        window: Option<&str>,
    ) -> bool {
        let (region, name) = match kind {
            CastKind::Monitor => (false, monitor.map(str::to_string)),
            CastKind::Region => (true, monitor.map(str::to_string)),
            CastKind::Window => (false, window.map(window_key)),
            _ => return false,
        };
        let Some(name) = name.filter(|m| !m.is_empty()) else {
            return false;
        };
        let name = name.as_str();
        let key = (region, name.to_string());
        if on {
            if self
                .own_until
                .get(name)
                .is_some_and(|t| *t > Instant::now())
            {
                *self.own_casts.entry(key).or_default() += 1;
                return true;
            }
            return false;
        }
        match self.own_casts.get_mut(&key) {
            Some(n) => {
                *n -= 1;
                if *n == 0 {
                    self.own_casts.remove(&key);
                }
                true
            }
            None => false,
        }
    }

    /// Raw and published agree: cancel any debounce, and while on, follow
    /// share-set / indicator changes at once. Otherwise keep one pending
    /// deadline, measured from when the states first diverged.
    fn settle(&mut self) {
        if self.raw.active() == self.published.is_some() {
            self.deadline = None;
            if self.published.is_some() {
                self.publish(Some(self.current()));
            }
        } else if self.deadline.is_none() {
            let delay = if self.raw.active() {
                self.cfg.show_delay_ms
            } else {
                self.cfg.hide_delay_ms
            };
            if delay == 0 {
                self.on_deadline();
            } else {
                self.deadline = Some(Instant::now() + Duration::from_millis(delay));
            }
        }
    }

    /// Hold on at once when a share is on; off only after a full hide delay of
    /// continuous silence, so picker flicker never un-hides popups.
    fn update_hold(&mut self) {
        if self.raw.active() {
            self.hold_deadline = None;
            if !self.hold {
                self.hold = true;
                self.exposure.held = true;
                debug::log("privacy hold on");
                self.bus.publish(Event::ShareHold(true));
            }
        } else if self.hold && self.hold_deadline.is_none() {
            if self.cfg.hide_delay_ms == 0 {
                self.release_hold();
            } else {
                self.hold_deadline =
                    Some(Instant::now() + Duration::from_millis(self.cfg.hide_delay_ms));
            }
        }
    }

    fn release_hold(&mut self) {
        self.hold_deadline = None;
        if self.hold && !self.raw.active() {
            self.hold = false;
            debug::log("privacy hold released");
            self.bus.publish(Event::ShareHold(false));
            self.exposure = Exposure::default();
            self.publish_exposure();
        }
    }

    /// A share went on: remember which monitors it shows. Nameless or unknown
    /// kinds expose everything (009 fail-safe); a window exposes no monitor.
    fn expose(&mut self, kind: CastKind, monitor: Option<&str>) {
        match (kind, monitor.filter(|m| !m.is_empty())) {
            (CastKind::Window, _) => {}
            (CastKind::Monitor | CastKind::Region, Some(name)) => {
                if let Err(i) = self
                    .exposure
                    .monitors
                    .binary_search_by(|m| m.as_str().cmp(name))
                {
                    self.exposure.monitors.insert(i, name.to_string());
                }
            }
            _ => self.exposure.all = true,
        }
    }

    fn publish_exposure(&mut self) {
        if self.exposure != self.exposure_published {
            self.exposure_published = self.exposure.clone();
            self.bus
                .publish(Event::ShareExposure(self.exposure.clone()));
        }
    }

    fn on_deadline(&mut self) {
        self.deadline = None;
        if self.raw.active() != self.published.is_some() {
            let next = self.raw.active().then(|| self.current());
            self.publish(next);
        }
    }

    fn current(&self) -> Sharing {
        let (monitors, window) = self.raw.shared();
        let d = self.raw.detail();
        Sharing {
            monitors,
            window,
            indicator: self.comms.clone(),
            full: d.full,
            regions: d.regions,
            workspaces: d.workspaces,
            window_looks: d
                .windows
                .iter()
                .filter_map(|a| self.looks.get(a).map(|l| (a.clone(), *l)))
                .collect(),
            windows: d.windows,
        }
    }

    fn publish(&mut self, next: Option<Sharing>) {
        if next != self.published {
            debug::log(&match &next {
                Some(s) => format!(
                    "published: sharing full {:?} regions {:?} workspaces {:?} windows {:?} window {}",
                    s.full, s.regions, s.workspaces, s.windows, s.window
                ),
                None => "published: not sharing".into(),
            });
            self.published = next.clone();
            self.bus.publish(Event::SharingChanged(next));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::bus::Event;
    use spectra_core::model::{CastKind, Exposure, Roles, Sharing};
    use spectra_core::rt::sync::broadcast::Receiver;
    use spectra_core::rt::time::sleep;
    use std::time::Duration;

    fn ms(n: u64) -> Duration {
        Duration::from_millis(n)
    }

    fn roles(comms: Option<&str>) -> Event {
        Event::RolesChanged(Roles {
            main: None,
            comms: comms.map(Into::into),
            media: None,
            ..Default::default()
        })
    }

    fn cast(bus: &Bus, on: bool, kind: CastKind, monitor: Option<&str>) {
        bus.publish(Event::Screencast {
            on,
            kind,
            monitor: monitor.map(Into::into),
            workspace: None,
            window: None,
        });
    }

    fn cast_ws(bus: &Bus, on: bool, workspace: &str) {
        bus.publish(Event::Screencast {
            on,
            kind: CastKind::Workspace,
            monitor: None,
            workspace: Some(workspace.into()),
            window: None,
        });
    }

    fn cast_win(bus: &Bus, on: bool, address: Option<&str>) {
        bus.publish(Event::Screencast {
            on,
            kind: CastKind::Window,
            monitor: None,
            workspace: None,
            window: address.map(Into::into),
        });
    }

    fn drain(rx: &mut Receiver<Event>) -> Vec<Option<Sharing>> {
        let mut out = vec![];
        while let Ok(ev) = rx.try_recv() {
            if let Event::SharingChanged(s) = ev {
                out.push(s);
            }
        }
        out
    }

    fn sharing(monitors: &[&str], window: bool, indicator: Option<&str>) -> Option<Sharing> {
        Some(Sharing {
            monitors: monitors.iter().map(|s| s.to_string()).collect(),
            window,
            indicator: indicator.map(Into::into),
            full: monitors.iter().map(|s| s.to_string()).collect(),
            ..Default::default()
        })
    }

    /// A still screen makes Hyprland say "stopped" after 500 ms
    /// and "started" with the next frame; with the portal stream still
    /// running, the share (and its privacy) stays.
    #[spectra_core::rt::test(paused)]
    async fn still_screen_keeps_sharing_while_the_stream_runs() {
        let (bus, mut rx) = start();
        bus.publish(Event::ShareStreams(1));
        cast_win(&bus, true, Some("0x1"));
        sleep(ms(2100)).await;
        assert!(drain(&mut rx).pop().flatten().is_some());
        cast_win(&bus, false, Some("0x1"));
        sleep(ms(10_000)).await;
        let evs = drain(&mut rx);
        assert!(!evs.contains(&None), "ended while the stream runs: {evs:?}");
        // Opening windows and so on: frames again.
        cast_win(&bus, true, Some("0x1"));
        cast_win(&bus, false, Some("0x1"));
        // The real end: the stream goes.
        bus.publish(Event::ShareStreams(0));
        sleep(ms(2100)).await;
        assert_eq!(drain(&mut rx).pop(), Some(None));
    }

    /// Share window A, switch to window
    /// B (xdph closes A's stream, opens B's), B stays still for a while (no
    /// event), then moves to another workspace (frames: B's start), still
    /// again (idle stop). The share never ends; the frame goes to B.
    #[spectra_core::rt::test(paused)]
    async fn switch_window_then_move_never_ends_the_share() {
        let (bus, mut rx) = start();
        bus.publish(Event::ShareStreams(1));
        cast_win(&bus, true, Some("0xa"));
        sleep(ms(2100)).await;
        assert!(drain(&mut rx).pop().flatten().is_some());
        cast_win(&bus, false, Some("0xa"));
        bus.publish(Event::ShareStreams(0));
        sleep(ms(80)).await;
        bus.publish(Event::ShareStreams(1));
        sleep(ms(5000)).await;
        cast_win(&bus, true, Some("0xb"));
        sleep(ms(10)).await;
        cast_win(&bus, false, Some("0xb"));
        sleep(ms(10_000)).await;
        let (mut evs, mut released) = (vec![], false);
        while let Ok(ev) = rx.try_recv() {
            match ev {
                Event::SharingChanged(s) => evs.push(s),
                Event::ShareHold(false) => released = true,
                _ => {}
            }
        }
        assert!(!evs.contains(&None), "the share ended: {evs:?}");
        assert!(!released, "privacy released");
        let last = evs.last().cloned().flatten().expect("an update");
        assert_eq!(last.windows, vec!["0xb".to_string()]);
    }

    #[spectra_core::rt::test(paused)]
    async fn workspace_and_window_targets_published() {
        let (bus, mut rx) = start();
        cast_ws(&bus, true, "3");
        cast_win(&bus, true, Some("0x55aa"));
        cast(&bus, true, CastKind::Region, Some("DP-2"));
        sleep(ms(2100)).await;
        let got = drain(&mut rx).pop().flatten().expect("sharing");
        assert_eq!(got.workspaces, vec!["3".to_string()]);
        assert_eq!(got.windows, vec!["0x55aa".to_string()]);
        assert_eq!(got.regions, vec!["DP-2".to_string()]);
        assert!(got.full.is_empty());
        assert!(got.window);
        // Its corners and border arrive after the address.
        let look = WindowLook {
            rounding: 10.0,
            power: 2.0,
            border: 2.0,
        };
        bus.publish(Event::ShareWindowLook {
            address: "0x55aa".into(),
            look,
        });
        sleep(ms(10)).await;
        let got = drain(&mut rx).pop().flatten().expect("look");
        assert_eq!(got.window_looks.get("0x55aa"), Some(&look));
        // A window ending updates at once while the share goes on.
        cast_win(&bus, false, Some("0x55aa"));
        sleep(ms(10)).await;
        let got = drain(&mut rx).pop().flatten().expect("still sharing");
        assert!(got.windows.is_empty() && !got.window);
        // Workspace shares are privacy-wide like other unknown targets.
        cast_ws(&bus, false, "3");
        cast(&bus, false, CastKind::Region, Some("DP-2"));
        sleep(ms(2100)).await;
        assert_eq!(drain(&mut rx).pop(), Some(None));
    }

    fn start() -> (Bus, Receiver<Event>) {
        let d = Config::default();
        start_with(d.show_delay_ms, d.hide_delay_ms)
    }

    fn start_with(show: u64, hide: u64) -> (Bus, Receiver<Event>) {
        let bus = Bus::new();
        let rx = bus.subscribe();
        let cfg = Config {
            show_delay_ms: show,
            hide_delay_ms: hide,
            ..Default::default()
        };
        spectra_core::rt::spawn(run(bus.clone(), cfg));
        (bus, rx)
    }

    fn own(bus: &Bus, monitors: &[&str]) {
        bus.publish(Event::OwnCapture {
            monitors: monitors.iter().map(|m| m.to_string()).collect(),
            windows: Vec::new(),
        });
    }

    fn own_windows(bus: &Bus, windows: &[&str]) {
        bus.publish(Event::OwnCapture {
            monitors: Vec::new(),
            windows: windows.iter().map(|m| m.to_string()).collect(),
        });
    }

    #[spectra_core::rt::test(paused)]
    async fn own_window_capture_is_not_a_share() {
        let (bus, mut rx) = start();
        // The picker names it without 0x (xdph's list, Quickshell's address).
        own_windows(&bus, &["55aa10"]);
        sleep(ms(10)).await;
        cast_win(&bus, true, Some("0x55aa10"));
        sleep(ms(600)).await;
        cast_win(&bus, false, Some("0x55aa10"));
        sleep(ms(5000)).await;
        assert_eq!(shares(&mut rx), 0);
    }

    #[spectra_core::rt::test(paused)]
    async fn own_window_capture_leaves_other_windows_shares() {
        let (bus, mut rx) = start();
        own_windows(&bus, &["0x55aa10"]);
        sleep(ms(10)).await;
        cast_win(&bus, true, Some("0x77bb20"));
        sleep(ms(10)).await;
        assert!(holds(&mut rx).contains(&true), "another window");
        let (bus, mut rx) = start();
        own_windows(&bus, &["0x55aa10"]);
        sleep(ms(10)).await;
        // A title that matched no single window: unknown, so a share.
        cast_win(&bus, true, None);
        sleep(ms(10)).await;
        assert!(holds(&mut rx).contains(&true), "unknown window");
        let (bus, mut rx) = start();
        own_windows(&bus, &["0x55aa10"]);
        sleep(ms(2100)).await;
        cast_win(&bus, true, Some("0x55aa10"));
        sleep(ms(10)).await;
        assert!(holds(&mut rx).contains(&true), "expired");
    }

    fn shares(rx: &mut Receiver<Event>) -> usize {
        let mut n = 0;
        while let Ok(ev) = rx.try_recv() {
            if matches!(
                ev,
                Event::ShareHold(_) | Event::SharingChanged(_) | Event::ShareExposure(_)
            ) {
                n += 1;
            }
        }
        n
    }

    #[spectra_core::rt::test(paused)]
    async fn own_capture_is_not_a_share() {
        let (bus, mut rx) = start();
        own(&bus, &["DP-1", "DP-2"]);
        sleep(ms(10)).await;
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        cast(&bus, true, CastKind::Region, Some("DP-2"));
        sleep(ms(5000)).await;
        cast(&bus, false, CastKind::Monitor, Some("DP-1"));
        cast(&bus, false, CastKind::Region, Some("DP-2"));
        sleep(ms(5000)).await;
        assert_eq!(shares(&mut rx), 0);
    }

    #[spectra_core::rt::test(paused)]
    async fn own_capture_other_monitor_or_window_is_a_share() {
        let (bus, mut rx) = start();
        own(&bus, &["DP-1"]);
        sleep(ms(10)).await;
        cast(&bus, true, CastKind::Monitor, Some("DP-2"));
        sleep(ms(10)).await;
        assert!(holds(&mut rx).contains(&true), "other monitor");
        let (bus, mut rx) = start();
        own(&bus, &["DP-1"]);
        sleep(ms(10)).await;
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(10)).await;
        assert!(holds(&mut rx).contains(&true), "window");
    }

    #[spectra_core::rt::test(paused)]
    async fn own_capture_window_expires() {
        let (bus, mut rx) = start();
        own(&bus, &["DP-1"]);
        sleep(ms(2100)).await;
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10)).await;
        assert!(holds(&mut rx).contains(&true));
    }

    #[spectra_core::rt::test(paused)]
    async fn real_share_during_own_copy_still_counts() {
        let (bus, mut rx) = start();
        own(&bus, &["DP-1"]);
        sleep(ms(10)).await;
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(3000)).await;
        // A real share of the same monitor, after the window.
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10)).await;
        assert!(holds(&mut rx).contains(&true));
        // The first stop is the own copy's; the share goes on.
        cast(&bus, false, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10_000)).await;
        assert!(!holds(&mut rx).contains(&false));
        cast(&bus, false, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10_000)).await;
        assert_eq!(holds(&mut rx), vec![false]);
    }

    #[spectra_core::rt::test(paused)]
    async fn nothing_at_start() {
        let (_bus, mut rx) = start();
        sleep(ms(5000)).await;
        assert!(drain(&mut rx).is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn monitor_flicker_no_blink() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(1000)).await;
        cast(&bus, false, CastKind::Monitor, Some("DP-1"));
        sleep(ms(1000)).await;
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(1900)).await;
        assert!(drain(&mut rx).is_empty(), "nothing before 3.9s");
        sleep(ms(200)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&["DP-1"], false, None)]);
        sleep(ms(10_000)).await;
        assert!(drain(&mut rx).is_empty(), "no None, no repeat Some");
    }

    #[spectra_core::rt::test(paused)]
    async fn window_slow_picker_no_blink() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(1000)).await;
        cast(&bus, false, CastKind::Window, None);
        sleep(ms(4000)).await;
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(1900)).await;
        assert!(drain(&mut rx).is_empty(), "nothing before 6.9s");
        sleep(ms(200)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], true, None)]);
        sleep(ms(10_000)).await;
        assert!(drain(&mut rx).is_empty(), "no None");
    }

    #[spectra_core::rt::test(paused)]
    async fn short_blip_never_publishes() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(500)).await;
        cast(&bus, false, CastKind::Window, None);
        sleep(ms(10_000)).await;
        assert!(drain(&mut rx).is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn instant_show_with_zero_delay() {
        let (bus, mut rx) = start_with(0, 2000);
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(100)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], true, None)]);
    }

    #[spectra_core::rt::test(paused)]
    async fn stop_after_hide_delay() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(3000)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], true, None)]);
        cast(&bus, false, CastKind::Window, None);
        sleep(ms(1900)).await;
        assert!(drain(&mut rx).is_empty(), "not before 4.9s");
        sleep(ms(200)).await;
        assert_eq!(drain(&mut rx), vec![None]);
    }

    #[spectra_core::rt::test(paused)]
    async fn custom_delays() {
        let (bus, mut rx) = start_with(1000, 500);
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(900)).await;
        assert!(drain(&mut rx).is_empty(), "not before 0.9s");
        sleep(ms(200)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], true, None)]);
        sleep(ms(1900)).await;
        cast(&bus, false, CastKind::Window, None);
        sleep(ms(400)).await;
        assert!(drain(&mut rx).is_empty());
        sleep(ms(200)).await;
        assert_eq!(drain(&mut rx), vec![None]);
    }

    #[spectra_core::rt::test(paused)]
    async fn off_flicker_keeps_sharing() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(3000)).await;
        drain(&mut rx);
        cast(&bus, false, CastKind::Window, None);
        sleep(ms(1000)).await;
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(10_000)).await;
        assert!(drain(&mut rx).is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn overlap_keeps_sharing() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(3000)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&["DP-1"], false, None)]);
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(10)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&["DP-1"], true, None)]);
        cast(&bus, false, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], true, None)]);
        sleep(ms(10_000)).await;
        assert!(drain(&mut rx).is_empty(), "still sharing via the window");
        cast(&bus, false, CastKind::Window, None);
        sleep(ms(1900)).await;
        assert!(drain(&mut rx).is_empty());
        sleep(ms(200)).await;
        assert_eq!(drain(&mut rx), vec![None]);
    }

    #[spectra_core::rt::test(paused)]
    async fn region_share_publishes() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Region, Some("DP-1"));
        sleep(ms(2100)).await;
        let want = Sharing {
            monitors: vec!["DP-1".into()],
            regions: vec!["DP-1".into()],
            ..Default::default()
        };
        assert_eq!(drain(&mut rx), vec![Some(want)]);
    }

    #[spectra_core::rt::test(paused)]
    async fn unmatched_stop_stays_off() {
        let (bus, mut rx) = start();
        cast(&bus, false, CastKind::Monitor, Some("DP-1"));
        cast(&bus, false, CastKind::Window, None);
        sleep(ms(10_000)).await;
        assert!(drain(&mut rx).is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn nameless_monitor_share_publishes() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Monitor, Some(""));
        sleep(ms(2100)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], false, None)]);
    }

    #[spectra_core::rt::test(paused)]
    async fn share_raw_published_immediately() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(10)).await;
        let mut evs = vec![];
        while let Ok(ev) = rx.try_recv() {
            // The indicator slice goes out at start.
            if !matches!(ev, Event::Slice(_)) {
                evs.push(ev);
            }
        }
        assert!(matches!(evs[0], Event::Screencast { .. }));
        assert!(matches!(evs[1], Event::ShareHold(true)));
        assert!(matches!(evs[2], Event::ShareExposure(_)));
        assert_eq!(evs.len(), 3, "no SharingChanged yet");
    }

    fn holds(rx: &mut Receiver<Event>) -> Vec<bool> {
        let mut out = vec![];
        while let Ok(ev) = rx.try_recv() {
            if let Event::ShareHold(h) = ev {
                out.push(h);
            }
        }
        out
    }

    #[spectra_core::rt::test(paused)]
    async fn hold_survives_preview_flicker() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(1000)).await;
        cast(&bus, false, CastKind::Monitor, Some("DP-1"));
        sleep(ms(1000)).await;
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10_000)).await;
        assert_eq!(holds(&mut rx), vec![true]);
    }

    #[spectra_core::rt::test(paused)]
    async fn hold_releases_after_hide_delay() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(3000)).await;
        assert_eq!(holds(&mut rx), vec![true]);
        cast(&bus, false, CastKind::Window, None);
        sleep(ms(1900)).await;
        assert!(holds(&mut rx).is_empty(), "not before 4.9s");
        sleep(ms(200)).await;
        assert_eq!(holds(&mut rx), vec![false]);
    }

    #[spectra_core::rt::test(paused)]
    async fn no_hold_false_if_never_true() {
        let (bus, mut rx) = start();
        cast(&bus, false, CastKind::Window, None);
        sleep(ms(10_000)).await;
        assert!(holds(&mut rx).is_empty());
    }

    #[spectra_core::rt::test(paused)]
    async fn indicator_monitor_list_resolves_selectors() {
        use spectra_core::model::{ShareIndicator, ShareMonitors, Snapshot};
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let cfg = Config {
            indicator: ShareIndicator {
                monitors: ShareMonitors::List(vec!["comms".into(), "desc:AOC".into()]),
                ..Default::default()
            },
            ..Default::default()
        };
        spectra_core::rt::spawn(run(bus.clone(), cfg));
        let mon = |name: &str, description: &str| Monitor {
            name: name.into(),
            description: description.into(),
            ..Default::default()
        };
        bus.publish(Event::WindowsChanged(Snapshot {
            monitors: vec![mon("DP-1", "Dell"), mon("DP-2", "AOC Y"), mon("DP-3", "")],
            windows: vec![],
        }));
        bus.publish(roles(Some("DP-3")));
        sleep(ms(10)).await;
        let mut last = None;
        while let Ok(ev) = rx.try_recv() {
            if let Some(i) = ev.part::<ShareIndicator>() {
                last = Some(i.clone());
            }
        }
        assert_eq!(
            last.map(|i| i.monitors),
            Some(ShareMonitors::List(vec!["DP-3".into(), "DP-2".into()]))
        );
    }

    #[spectra_core::rt::test(paused)]
    async fn indicator_from_roles() {
        let (bus, mut rx) = start();
        bus.publish(roles(Some("DP-3")));
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(3000)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], true, Some("DP-3"))]);
    }

    #[spectra_core::rt::test(paused)]
    async fn roles_change_while_sharing_republishes() {
        let (bus, mut rx) = start();
        bus.publish(roles(Some("DP-3")));
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(3000)).await;
        drain(&mut rx);
        bus.publish(roles(Some("DP-2")));
        sleep(ms(10)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], true, Some("DP-2"))]);
        // Same roles again: nothing new.
        bus.publish(roles(Some("DP-2")));
        sleep(ms(10)).await;
        assert!(drain(&mut rx).is_empty());
        bus.publish(roles(None));
        sleep(ms(10)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], true, None)]);
    }

    #[spectra_core::rt::test(paused)]
    async fn no_roles_means_null_indicator() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(3000)).await;
        assert_eq!(drain(&mut rx), vec![sharing(&[], true, None)]);
    }

    fn exposures(rx: &mut Receiver<Event>) -> Vec<Exposure> {
        let mut out = vec![];
        while let Ok(ev) = rx.try_recv() {
            if let Event::ShareExposure(e) = ev {
                out.push(e);
            }
        }
        out
    }

    fn expo(held: bool, all: bool, monitors: &[&str]) -> Exposure {
        Exposure {
            held,
            all,
            monitors: monitors.iter().map(|s| s.to_string()).collect(),
        }
    }

    #[spectra_core::rt::test(paused)]
    async fn exposure_immediate() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10)).await;
        assert_eq!(exposures(&mut rx), vec![expo(true, false, &["DP-1"])]);
    }

    #[spectra_core::rt::test(paused)]
    async fn exposure_window_only() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Window, None);
        sleep(ms(10)).await;
        assert_eq!(exposures(&mut rx), vec![expo(true, false, &[])]);
    }

    #[spectra_core::rt::test(paused)]
    async fn exposure_nameless_is_all() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Monitor, None);
        sleep(ms(10)).await;
        assert_eq!(exposures(&mut rx), vec![expo(true, true, &[])]);
    }

    #[spectra_core::rt::test(paused)]
    async fn exposure_sticky_until_release() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Monitor, Some("DP-3"));
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10)).await;
        assert_eq!(
            exposures(&mut rx).last(),
            Some(&expo(true, false, &["DP-1", "DP-3"]))
        );
        cast(&bus, false, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10)).await;
        assert!(exposures(&mut rx).is_empty(), "stopping one keeps both");
        cast(&bus, false, CastKind::Monitor, Some("DP-3"));
        sleep(ms(1900)).await;
        assert!(exposures(&mut rx).is_empty(), "not before the hide delay");
        sleep(ms(200)).await;
        assert_eq!(exposures(&mut rx), vec![Exposure::default()]);
    }

    #[spectra_core::rt::test(paused)]
    async fn exposure_no_duplicates() {
        let (bus, mut rx) = start();
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        cast(&bus, true, CastKind::Monitor, Some("DP-1"));
        sleep(ms(10)).await;
        assert_eq!(exposures(&mut rx).len(), 1);
    }
}

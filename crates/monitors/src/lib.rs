pub mod feature;
pub use feature::MonitorsFeature;

pub mod displays;
pub mod layouts;
pub mod resolve;

use std::collections::BTreeMap;
use std::path::PathBuf;

use serde::{Deserialize, Serialize};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{MainFrom, Monitor, Roles, stable_selector};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::time::sleep_until;

/// `[monitors]` config: which monitor plays which role. A monitor spec is a
/// connector (`"DP-3"`), `"make:<make>"`, `"model:<model>"`,
/// `"serial:<serial>"` or `"desc:<start of description>"`; connectors change
/// with ports and cables, the others don't.
#[derive(Deserialize, Default, Debug, Clone, schemars::JsonSchema)]
#[serde(default)]
pub struct Config {
    /// The main monitor (a monitor spec). Default: the largest monitor.
    pub main: Option<String>,
    /// The monitor for calls and screen shares: a monitor spec or a role
    /// (`secondary`, `left-of-main`, `right-of-main`, `leftmost`,
    /// `rightmost`); none by default.
    pub comms: Option<String>,
    /// The monitor for media: a monitor spec or a role, as `comms`; none by
    /// default.
    pub media: Option<String>,
    /// Right-click a desktop widget to pick its monitor on a map ("Show
    /// on"), remembered across restarts. Off: a right click does what it
    /// did without it and remembered picks are set aside (kept, not used),
    /// so each widget's `monitor` key applies.
    pub widget_menu: bool,
    /// Dock and undock layouts: remember which workspaces were on which
    /// monitor per set of connected monitors, and put them back when a
    /// known set is plugged in again (a 3 s pill says so). Default: on
    /// once a laptop panel (`eDP`, `LVDS`, `DSI`) was seen, so a desktop
    /// is untouched. `spectra monitors layouts` lists and forgets them.
    pub layouts: Option<bool>,
}

/// What was picked at runtime (120), in `monitors.json`: widget -> the
/// stable selector of its monitor.
#[derive(Serialize, Deserialize, Default, Debug, Clone, PartialEq)]
#[serde(default)]
pub struct Choices {
    pub widgets: BTreeMap<String, String>,
}

/// A widget id a client may name: short, lowercase, no paths.
fn valid_widget(w: &str) -> bool {
    !w.is_empty()
        && w.len() <= 32
        && w.bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
}

struct State {
    cfg: Config,
    path: PathBuf,
    choices: Choices,
    monitors: Option<Vec<Monitor>>,
    last: Option<Roles>,
    /// The main monitor picked on the Displays page for this set.
    main_override: Option<String>,
}

impl State {
    fn pick(&mut self, widget: &str, monitor: Option<&str>) {
        if !self.cfg.widget_menu {
            eprintln!("monitors: widget pick ignored ([monitors] widget_menu is off)");
            return;
        }
        if !valid_widget(widget) {
            eprintln!("monitors: {widget:?} is not a widget");
            return;
        }
        let all = self.monitors.as_deref().unwrap_or_default();
        match monitor {
            None => {
                self.choices.widgets.remove(widget);
            }
            Some(name) => match all.iter().find(|m| m.name == name) {
                Some(m) => {
                    self.choices
                        .widgets
                        .insert(widget.into(), stable_selector(m, all));
                }
                None => {
                    eprintln!("monitors: {name} is not connected");
                    return;
                }
            },
        }
        spectra_core::choices::save(&self.path, &self.choices, "monitors");
    }

    /// `[monitors]` with the page's main monitor over `main`.
    fn effective(&self) -> std::borrow::Cow<'_, Config> {
        match &self.main_override {
            Some(m) => std::borrow::Cow::Owned(Config {
                main: Some(m.clone()),
                ..self.cfg.clone()
            }),
            None => std::borrow::Cow::Borrowed(&self.cfg),
        }
    }

    fn main_from(&self) -> MainFrom {
        match (&self.main_override, &self.cfg.main) {
            (Some(_), _) => MainFrom::Page,
            (None, Some(_)) => MainFrom::Config,
            (None, None) => MainFrom::Largest,
        }
    }

    fn roles(&self) -> Option<Roles> {
        Some(resolve::roles(&self.effective(), self.monitors.as_ref()?))
    }

    /// Publishes `RolesChanged` when the roles differ from the last ones.
    fn publish(&mut self, bus: &Bus) {
        let Some(ms) = &self.monitors else { return };
        let mut roles = resolve::roles(&self.effective(), ms);
        roles.widget_menu = self.cfg.widget_menu;
        if roles.widget_menu {
            roles.widgets = resolve::widgets(&self.choices.widgets, &roles, ms);
        }
        if self.last.as_ref() != Some(&roles) {
            self.last = Some(roles.clone());
            bus.publish(Event::RolesChanged(roles));
        }
    }
}

/// Publishes `RolesChanged` when the resolved roles differ from the last
/// published ones. Nothing is published before the first snapshot. `state`:
/// where the widgets' picked monitors are kept (`monitors.json`; the dock
/// layouts beside it in `layouts.json`).
pub fn run(
    bus: Bus,
    cfg: Config,
    state: PathBuf,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    run_with(bus, cfg, state, None)
}

/// `run` with the display service (182) beside the roles.
pub fn run_with(
    bus: Bus,
    cfg: Config,
    state: PathBuf,
    mut displays: Option<displays::Displays>,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut layouts = layouts::Keep::load(cfg.layouts, state.with_file_name("layouts.json"));
        let mut st = State {
            choices: spectra_core::choices::load(&state, "monitors"),
            cfg,
            path: state,
            monitors: None,
            last: None,
            main_override: None,
        };
        loop {
            let deadline = displays.as_ref().and_then(|d| d.deadline());
            let ev = match deadline {
                Some(at) => spectra_core::select! {
                    ev = rx.recv() => Some(ev),
                    _ = sleep_until(at) => None,
                },
                None => Some(rx.recv().await),
            };
            let Some(ev) = ev else {
                if let Some(d) = &mut displays {
                    d.expire().await;
                    publish_displays(d, &bus);
                }
                continue;
            };
            match ev {
                Ok(Event::WindowsChanged(snap)) => {
                    let held = layouts.snapshot(&snap, &bus);
                    st.monitors = Some(snap.monitors.clone());
                    if let Some(d) = &mut displays {
                        st.main_override = d.main_override();
                        let main = st.roles().and_then(|r| r.main);
                        d.snapshot(&snap, main, st.main_from(), held).await;
                        // The set may have changed its main monitor.
                        st.main_override = d.main_override();
                        publish_displays(d, &bus);
                    }
                }
                Ok(Event::LidChanged(closed)) => {
                    if let Some(d) = &mut displays {
                        d.lid(closed);
                    }
                    continue;
                }
                Ok(Event::Client(ClientMsg::LayoutForget { layout })) => {
                    layouts.forget(&layout, &bus);
                    continue;
                }
                Ok(Event::Flush) => {
                    layouts.flush();
                    continue;
                }
                Ok(Event::Client(ClientMsg::WidgetMonitor { widget, monitor })) => {
                    st.pick(&widget, monitor.as_deref())
                }
                Ok(Event::Client(msg)) => {
                    let Some(d) = &mut displays else { continue };
                    if !d.client(&msg).await {
                        continue;
                    }
                    st.main_override = d.main_override();
                    publish_displays(d, &bus);
                }
                Ok(_) => continue,
                Err(RecvError::Lagged(n)) => {
                    eprintln!("monitors: bus lagged, skipped {n} events");
                }
                Err(RecvError::Closed) => return Ok(()),
            }
            st.publish(&bus);
        }
    }
}

fn publish_displays(d: &mut displays::Displays, bus: &Bus) {
    if let Some(info) = d.info() {
        bus.publish(Event::slice(info));
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{Monitor, Snapshot};
    use spectra_core::rt::time::timeout;
    use std::time::Duration;

    fn snap(mons: &[(&str, i32)]) -> Snapshot {
        Snapshot {
            monitors: mons
                .iter()
                .map(|(n, x)| Monitor {
                    name: (*n).into(),
                    x: *x,
                    width: 2560,
                    height: 1440,
                    active_ws: 1,
                    special_ws: None,
                    description: String::new(),
                    ..Default::default()
                })
                .collect(),
            windows: vec![],
        }
    }

    async fn collect(rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>) -> Vec<Roles> {
        let mut out = Vec::new();
        let _ = timeout(Duration::from_millis(300), async {
            loop {
                if let Event::RolesChanged(r) = rx.recv().await.unwrap() {
                    out.push(r);
                }
            }
        })
        .await;
        out
    }

    /// A state file never written (these tests pick nothing).
    fn nowhere() -> PathBuf {
        PathBuf::from("/nonexistent/spectra-monitors.json")
    }

    fn menu_on() -> Config {
        Config {
            widget_menu: true,
            ..cfg()
        }
    }

    #[spectra_core::rt::test]
    async fn widget_menu_off_by_default_ignores_picks() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("monitors.json");
        std::fs::write(&path, r#"{"widgets":{"media":"DP-2"}}"#).unwrap();
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let task = spectra_core::rt::spawn(run(bus.clone(), cfg(), path.clone()));
        bus.publish(Event::WindowsChanged(snap(&[("DP-1", 0), ("DP-2", 2560)])));
        bus.publish(Event::Client(ClientMsg::WidgetMonitor {
            widget: "weather".into(),
            monitor: Some("DP-2".into()),
        }));
        let got = collect(&mut rx).await;
        assert_eq!(got.len(), 1);
        assert!(!got[0].widget_menu);
        assert!(got[0].widgets.is_empty(), "remembered picks set aside");
        task.abort();
        let saved: Choices = spectra_core::choices::load(&path, "t");
        assert_eq!(saved.widgets.len(), 1, "kept, the pick not added");
        assert_eq!(saved.widgets["media"], "DP-2");
    }

    fn cfg() -> Config {
        Config {
            comms: Some("DP-3".into()),
            ..Config::default()
        }
    }

    #[spectra_core::rt::test]
    async fn publishes_on_first_snapshot() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(run(bus.clone(), cfg(), nowhere()));
        assert!(collect(&mut rx).await.is_empty());
        bus.publish(Event::WindowsChanged(snap(&[("DP-1", 0), ("DP-3", 2560)])));
        let got = collect(&mut rx).await;
        assert_eq!(got.len(), 1);
        assert_eq!(got[0].main.as_deref(), Some("DP-1"));
        assert_eq!(got[0].comms.as_deref(), Some("DP-3"));
    }

    #[spectra_core::rt::test]
    async fn no_republish_when_unchanged() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(run(bus.clone(), cfg(), nowhere()));
        for _ in 0..3 {
            bus.publish(Event::WindowsChanged(snap(&[("DP-1", 0), ("DP-3", 2560)])));
        }
        assert_eq!(collect(&mut rx).await.len(), 1);
    }

    #[spectra_core::rt::test]
    async fn unplug_then_replug() {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(run(bus.clone(), cfg(), nowhere()));
        bus.publish(Event::WindowsChanged(snap(&[("DP-1", 0), ("DP-3", 2560)])));
        bus.publish(Event::WindowsChanged(snap(&[("DP-1", 0)])));
        bus.publish(Event::WindowsChanged(snap(&[("DP-1", 0), ("DP-3", 2560)])));
        let comms: Vec<_> = collect(&mut rx)
            .await
            .into_iter()
            .map(|r| r.comms)
            .collect();
        assert_eq!(comms, vec![Some("DP-3".into()), None, Some("DP-3".into())]);
    }

    fn described(mons: &[(&str, i32, &str)]) -> Event {
        let mut s = snap(&mons.iter().map(|(n, x, _)| (*n, *x)).collect::<Vec<_>>());
        for (m, (_, _, serial)) in s.monitors.iter_mut().zip(mons) {
            m.serial = (*serial).into();
        }
        Event::WindowsChanged(s)
    }

    #[spectra_core::rt::test]
    async fn widget_pick_is_remembered_by_serial() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("monitors.json");
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let task = spectra_core::rt::spawn(run(bus.clone(), menu_on(), path.clone()));
        bus.publish(described(&[("DP-1", 0, "A"), ("DP-2", 2560, "B")]));
        bus.publish(Event::Client(ClientMsg::WidgetMonitor {
            widget: "media".into(),
            monitor: Some("DP-2".into()),
        }));
        let got = collect(&mut rx).await;
        assert_eq!(got.last().unwrap().widgets["media"], "DP-2");
        task.abort();
        let saved: Choices = spectra_core::choices::load(&path, "t");
        assert_eq!(saved.widgets["media"], "serial:B");

        // A new run, the cables swapped: the pick follows the monitor.
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let task = spectra_core::rt::spawn(run(bus.clone(), menu_on(), path.clone()));
        bus.publish(described(&[("DP-2", 0, "A"), ("DP-1", 2560, "B")]));
        assert_eq!(collect(&mut rx).await[0].widgets["media"], "DP-1");
        bus.publish(Event::Client(ClientMsg::WidgetMonitor {
            widget: "media".into(),
            monitor: None,
        }));
        assert!(collect(&mut rx).await[0].widgets.is_empty());
        bus.publish(Event::Client(ClientMsg::WidgetMonitor {
            widget: "../x".into(),
            monitor: Some("DP-1".into()),
        }));
        assert!(collect(&mut rx).await.is_empty());
        task.abort();
    }
}

//! The calendar in Spectra (090): the daemon is one client of the calendar
//! service (`spectra-calendar`, spectra-org/calendar). While the calendar is on
//! with an account it keeps the service running (starts it when none
//! answers, unless it was quit on purpose (a `bye`, until a service answers
//! again) or is not installed), tells it
//! when a screen is shared (privacy, as before: share hold or sharing mode)
//! and publishes its state as `state.calendar` with the widget's monitors
//! and follow targets filled in (roles are Spectra's). Events never pass
//! through here: the shell's calendar module talks to the service itself.

pub mod feature;
pub use feature::CalendarFeature;

use std::path::PathBuf;
use std::time::Duration;

use spectra_calendar_core::Config;
use spectra_calendar_core::launch::{Ask, Build, Once, compare, why};
use spectra_calendar_core::protocol::{self, ClientMsg, ServerMsg};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{CalendarInfo, Monitor, Roles, widget_monitors_for};
use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_servicekit::backoff::Backoff;

/// Service starts: the first at once, then backing off to this.
const SPAWN_FIRST: Duration = Duration::from_secs(1);
const SPAWN_MAX: Duration = Duration::from_secs(30);
/// A connection closed sooner waits this long before the next try.
const SHORT: Duration = Duration::from_millis(200);

pub struct Opts {
    pub socket: PathBuf,
    /// The calendar config as the service sees it (calendar.toml or
    /// `[calendar]`).
    pub cfg: Config,
    /// Starts `spectra-calendar serve`.
    pub spawn: Box<dyn Fn() -> std::io::Result<()> + Send + Sync>,
    /// Which build `spawn` starts (108): a service of another install or
    /// build is asked to quit and started again.
    pub build: Build,
}

#[derive(Default)]
struct View {
    info: Option<CalendarInfo>,
    monitors: Vec<Monitor>,
    roles: Option<Roles>,
    /// `privacy.calendar` as the modes resolve it (127).
    private: bool,
    last: Option<CalendarInfo>,
}

impl View {
    fn sharing(&self) -> bool {
        self.private
    }

    /// `state.calendar`: the service's, else what the config says.
    fn publish(&mut self, bus: &Bus, cfg: &Config) {
        let mut i = self
            .info
            .clone()
            .unwrap_or_else(|| cfg.base_info(self.sharing()));
        let w = &mut i.widget;
        (w.monitors, w.follow_targets) = match &self.roles {
            Some(r) => (
                widget_monitors_for("calendar", &w.monitor, &self.monitors, r),
                r.select_ordered(&w.follow_monitors, &self.monitors),
            ),
            None => (Vec::new(), Vec::new()),
        };
        if self.last.as_ref() != Some(&i) {
            bus.publish(Event::slice(i.clone()));
            self.last = Some(i);
        }
    }

    /// True when the privacy the service must know changed.
    fn on_bus(&mut self, e: Event) -> bool {
        let before = self.sharing();
        match e {
            Event::WindowsChanged(s) => self.monitors = s.monitors,
            Event::RolesChanged(r) => self.roles = Some(r),
            Event::Settings { feature, values } if feature == "privacy" => {
                self.private = spectra_core::reactions::get(&values, "calendar", false)
            }
            _ => {}
        }
        before != self.sharing()
    }
}

/// The service should run (and the window is offered, 103): `[calendar]` on,
/// with or without an account (106 fix: Add account is in the window).
pub fn wanted(c: &Config) -> bool {
    c.enable
}

fn host(sharing: bool) -> String {
    protocol::line(&ClientMsg::Host { sharing })
}

pub fn run(bus: Bus, o: Opts) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut v = View::default();
        let mut may_spawn = wanted(&o.cfg);
        let mut backoff = Backoff::new(SPAWN_FIRST, SPAWN_MAX);
        let mut once = Once::default();
        // Asked to quit for another build (108): started again at once.
        let mut restarting = false;
        loop {
            if std::mem::take(&mut restarting) {
                may_spawn = wanted(&o.cfg);
                backoff.reset();
            }
            v.info = None;
            v.publish(&bus, &o.cfg);
            let Ok(s) = UnixStream::connect(&o.socket).await else {
                if may_spawn && backoff.due() {
                    match (o.spawn)() {
                        Ok(()) => {}
                        // Not installed: no calendar, and no log every few seconds.
                        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
                            eprintln!("calendar: spectra-calendar is not installed; no calendar");
                            may_spawn = false;
                        }
                        Err(e) => eprintln!("calendar: the service did not start: {e}"),
                    }
                }
                let poll = if backoff.started_within(Duration::from_secs(5)) {
                    Duration::from_millis(100)
                } else {
                    Duration::from_secs(1)
                };
                let sleep = spectra_core::rt::time::sleep(poll);
                let mut sleep = std::pin::pin!(sleep);
                loop {
                    spectra_core::select! {
                        () = &mut sleep => break,
                        e = rx.recv() => match e {
                            Ok(e) => { v.on_bus(e); v.publish(&bus, &o.cfg); }
                            Err(RecvError::Lagged(_)) => {}
                            Err(RecvError::Closed) => return Ok(()),
                        },
                    }
                }
                continue;
            };
            let up = std::time::Instant::now();
            let mut lines = BufReader::new(s.clone()).lines();
            let mut w = s;
            let hello = protocol::line(&ClientMsg::Hello {
                client: "spectra".into(),
            });
            if w.write_all(format!("{hello}{}", host(v.sharing())).as_bytes())
                .await
                .is_err()
            {
                continue;
            }
            loop {
                spectra_core::select! {
                    l = lines.next_line() => match l {
                        Ok(Some(l)) => match serde_json::from_str::<ServerMsg>(&l) {
                            Ok(ServerMsg::Hello { version, build, exe, pid }) => {
                                // One answers again (started by the CLI, the
                                // shell, a restart): an earlier quit no longer
                                // holds; when this one goes, a new one starts.
                                may_spawn = wanted(&o.cfg);
                                // 108: another version, install or build is
                                // stopped (held deletes go out first) and
                                // started again from our binary.
                                let r = why(version == protocol::VERSION, compare(&o.build, &Build { exe, id: build }), true);
                                match once.ask(pid, r.is_some()) {
                                    Ask::Replace => {
                                        eprintln!("calendar: the service is {}; restarting it", r.unwrap_or_default());
                                        restarting = true;
                                        if w.write_all(protocol::line(&ClientMsg::Quit).as_bytes()).await.is_err() {
                                            break;
                                        }
                                    }
                                    Ask::Left => eprintln!("calendar: the new service is {} too; left as it is", r.unwrap_or_default()),
                                    Ask::No => {}
                                }
                            }
                            Ok(ServerMsg::State { calendar }) => {
                                // 106: no server addresses, sign-in or test here.
                                v.info = Some(calendar.for_host());
                                v.publish(&bus, &o.cfg);
                            }
                            // Quit on purpose: not started again from here
                            // (unless we asked, for another build).
                            Ok(ServerMsg::Bye) => may_spawn = restarting,
                            _ => {}
                        },
                        _ => break,
                    },
                    e = rx.recv() => match e {
                        Ok(e) => {
                            if v.on_bus(e) && w.write_all(host(v.sharing()).as_bytes()).await.is_err() {
                                break;
                            }
                            v.publish(&bus, &o.cfg);
                        }
                        Err(RecvError::Lagged(_)) => {}
                        Err(RecvError::Closed) => return Ok(()),
                    },
                }
            }
            if up.elapsed() >= Duration::from_secs(10) {
                backoff.reset();
            } else if up.elapsed() < SHORT {
                // Turned away (a service stopping): not in a tight loop.
                spectra_core::rt::time::sleep(SHORT).await;
            }
        }
    }
}

#[cfg(test)]
mod tests;

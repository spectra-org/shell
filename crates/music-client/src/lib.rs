//! Music in Spectra (083): the daemon is one client of the music service
//! (`spectra-music`, spectra-org/music). It keeps the service running while music
//! is on (starts it when none answers, unless it was quit on purpose: a
//! `bye`, until a service answers again),
//! tells it when a screen is shared (privacy), and publishes its state as
//! `state.music` with the monitors filled in (roles are Spectra's). The
//! shell's music module talks to the service itself; nothing secret passes
//! through here, and no track text, ids or cover (`MusicInfo::for_host`).

pub mod feature;
pub use feature::MusicFeature;

use std::path::PathBuf;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Monitor, MusicInfo, Roles, widget_monitors_for};
use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_music_core::Config;
use spectra_music_core::config::Handover;
use spectra_music_core::launch::{Ask, Build, Once, compare, why};
use spectra_music_core::protocol::{self, ClientMsg, ServerMsg};
use spectra_servicekit::backoff::Backoff;

/// Service starts: the first at once, then backing off to this.
const SPAWN_FIRST: Duration = Duration::from_secs(1);
const SPAWN_MAX: Duration = Duration::from_secs(30);
/// A connection closed sooner waits this long before the next try.
const SHORT: Duration = Duration::from_millis(200);

pub struct Opts {
    pub socket: PathBuf,
    /// The music config as the service sees it (music.toml or `[music]`).
    pub cfg: Config,
    /// Starts `spectra-music serve [--take-over]`.
    pub spawn: Box<dyn Fn(bool) -> std::io::Result<()> + Send + Sync>,
    /// Which build the spawned binary is (108; 080's `player_handover =
    /// "build"`): a service of another install is replaced.
    pub build: Build,
}

#[derive(Default)]
struct View {
    info: Option<MusicInfo>,
    monitors: Vec<Monitor>,
    roles: Option<Roles>,
    /// `privacy.music` as the modes resolve it (127).
    private: bool,
    last: Option<MusicInfo>,
}

impl View {
    fn sharing(&self) -> bool {
        self.private
    }

    /// `state.music`: the service's, else what the config says (connecting).
    fn publish(&mut self, bus: &Bus, cfg: &Config) {
        let mut i = self.info.clone().unwrap_or_else(|| fallback(cfg));
        i.monitors = match &self.roles {
            Some(r) => widget_monitors_for("music", &i.monitor, &self.monitors, r),
            None => Vec::new(),
        };
        if self.last.as_ref() != Some(&i) {
            bus.publish(Event::slice(i.clone()));
            self.last = Some(i);
        }
    }

    fn on_bus(&mut self, e: Event) -> bool {
        let before = self.sharing();
        match e {
            Event::WindowsChanged(s) => self.monitors = s.monitors,
            Event::RolesChanged(r) => self.roles = Some(r),
            Event::Settings { feature, values } if feature == "privacy" => {
                self.private = spectra_core::reactions::get(&values, "music", false)
            }
            _ => {}
        }
        before != self.sharing()
    }
}

/// While the service is not there.
fn fallback(c: &Config) -> MusicInfo {
    MusicInfo {
        enable: c.enable,
        place: c.place.as_str().into(),
        window: c.window.as_str().into(),
        close: c.close.as_str().into(),
        shuffle_button: c.shuffle_button,
        position: c.position.as_str().into(),
        monitor: c.monitor.clone(),
        home: c.home.iter().map(|s| s.as_str().to_string()).collect(),
        home_look: c.home_look.as_str().into(),
        // Accounts added in the app are the service's to tell (106).
        status: if c.enable { "connecting" } else { "off" }.into(),
        layout: c.layout.info(),
        autoplay: spectra_music_core::model::MusicAutoplayInfo {
            on: c.autoplay.enable,
            enable: c.autoplay.enable,
            history: c.autoplay.history,
            source: c.autoplay.source.as_str().into(),
        },
        ..Default::default()
    }
}

fn wanted(c: &Config) -> bool {
    c.enable
}

/// Why the service that said hello should be replaced (108): another
/// protocol version, another install (a store path after `home-manager
/// switch`, the dev checkout), or a rebuild with `player_handover = "build"`.
fn replace(o: &Opts, version: u32, theirs: &Build) -> Option<&'static str> {
    why(
        version == protocol::VERSION,
        compare(&o.build, theirs),
        o.cfg.player_handover == Handover::Build,
    )
}

pub fn run(bus: Bus, o: Opts) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut v = View::default();
        let mut may_spawn = wanted(&o.cfg);
        let mut backoff = Backoff::new(SPAWN_FIRST, SPAWN_MAX);
        let mut once = Once::default();
        loop {
            v.info = None;
            v.publish(&bus, &o.cfg);
            let Ok(s) = UnixStream::connect(&o.socket).await else {
                if may_spawn
                    && backoff.due()
                    && let Err(e) = (o.spawn)(false)
                {
                    eprintln!("music: the service did not start: {e}");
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
            let first = format!(
                "{}{}",
                protocol::line(&ClientMsg::Hello {
                    client: "spectra".into()
                }),
                protocol::line(&ClientMsg::Host {
                    sharing: v.sharing()
                })
            );
            if w.write_all(first.as_bytes()).await.is_err() {
                continue;
            }
            loop {
                spectra_core::select! {
                    l = lines.next_line() => match l {
                        Ok(Some(l)) => match serde_json::from_str::<ServerMsg>(&l) {
                            Ok(ServerMsg::Hello { version, build, exe, pid }) => {
                                // One answers again (the app, the shell, a
                                // restart): an earlier quit no longer holds.
                                may_spawn = wanted(&o.cfg);
                                let why = replace(&o, version, &Build { exe, id: build });
                                match once.ask(pid, why.is_some()) {
                                    Ask::Replace => {
                                        eprintln!("music: the service is {}; a new one takes over", why.unwrap_or_default());
                                        if let Err(e) = (o.spawn)(true) {
                                            eprintln!("music: the service did not start: {e}");
                                        }
                                    }
                                    Ask::Left => eprintln!("music: the new service is {} too; left as it is", why.unwrap_or_default()),
                                    Ask::No => {}
                                }
                            }
                            // Privacy (AGENTS, 083): no track text, ids or
                            // cover, no library names, from the first moment.
                            Ok(ServerMsg::State { music }) => {
                                v.info = Some(music.for_host());
                                v.publish(&bus, &o.cfg);
                            }
                            // Quit on purpose: not started again from here
                            // (the app or the shell start it on use).
                            Ok(ServerMsg::Bye) => may_spawn = false,
                            _ => {}
                        },
                        _ => break,
                    },
                    e = rx.recv() => match e {
                        Ok(e) => {
                            if v.on_bus(e) {
                                let m = protocol::line(&ClientMsg::Host { sharing: v.sharing() });
                                if w.write_all(m.as_bytes()).await.is_err() {
                                    break;
                                }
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

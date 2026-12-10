//! The welcome on the first login (173): the daemon keeps welcome.json,
//! decides when it is due, reads the binds (through the hyprland feature),
//! runs the read-only checks and starts `spectra-signed-in.target`; the
//! shell draws the steps and opens the apps' own sign-ins.

pub mod checks;
pub mod config;
pub mod feature;
pub mod keys;
pub mod store;
pub mod units;

pub use config::{Config, Extra};
pub use feature::WelcomeFeature;

use std::future::Future;
use std::path::PathBuf;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Mode, WelcomeCheck, WelcomeInfo, WelcomeOp};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::{Instant, sleep_until};

use units::{SIGNED_IN, Units};

/// What the loop needs besides its config.
pub struct Setup {
    pub cfg: Config,
    pub cx: checks::Context,
    pub deps: checks::Deps,
    /// welcome.json.
    pub path: PathBuf,
    /// The daemon's start (a login), not a config reload.
    pub first: bool,
    /// How long one extra check may take.
    pub extra_limit: Duration,
}

/// Starts the signed-in target unless it is already started; true when
/// it is started now.
async fn sign_in(units: &dyn Units, started: &mut bool, why: &str) -> bool {
    if *started {
        return false;
    }
    *started = true;
    if units.is_active(SIGNED_IN).await {
        return false;
    }
    match units.start(SIGNED_IN).await {
        Ok(()) => {
            eprintln!("welcome: started {SIGNED_IN} ({why})");
            true
        }
        Err(e) => {
            eprintln!("welcome: {e:#}");
            false
        }
    }
}

fn blocked(modes: &[Mode]) -> bool {
    modes
        .iter()
        .any(|m| matches!(m, Mode::Gaming | Mode::Sharing | Mode::Locked))
}

struct Loop {
    s: Setup,
    info: WelcomeInfo,
    modes: Vec<Mode>,
    /// Closed or finished this session: not due again until the next login.
    dismissed: bool,
    started: bool,
    checks: mpsc::Sender<Vec<WelcomeCheck>>,
}

impl Loop {
    fn due(&self) -> bool {
        self.info.enable && !self.info.done && !self.dismissed && !blocked(&self.modes)
    }

    fn run_checks(&mut self, bus: &Bus) {
        bus.publish(Event::BindsQuery);
        self.info.checks = checks::pending(&self.s.cx, &self.s.cfg.extra);
        self.info.checking = true;
        let (d, cx, ex, lim) = (
            self.s.deps.clone(),
            self.s.cx.clone(),
            self.s.cfg.extra.clone(),
            self.s.extra_limit,
        );
        let tx = self.checks.clone();
        spectra_core::rt::spawn(async move {
            let _ = tx.send(checks::run(&d, &cx, &ex, lim).await).await;
        });
    }

    async fn op(&mut self, bus: &Bus, op: WelcomeOp, skipped: Vec<String>) {
        match op {
            WelcomeOp::Open => self.info.open = self.info.open.wrapping_add(1),
            WelcomeOp::Shown | WelcomeOp::Check => self.run_checks(bus),
            WelcomeOp::Close => self.dismissed = true,
            WelcomeOp::Done | WelcomeOp::Skip => {
                let skipped: Vec<String> = skipped.into_iter().take(32).collect();
                match store::write_done(&self.s.path, skipped) {
                    Ok(st) => {
                        self.info.done = true;
                        self.info.skipped = st.skipped;
                    }
                    Err(e) => eprintln!("welcome: writing {}: {e:#}", self.s.path.display()),
                }
                self.dismissed = true;
                let why = if op == WelcomeOp::Done {
                    "done"
                } else {
                    "skipped"
                };
                if sign_in(&*self.s.deps.units, &mut self.started, why).await {
                    self.info.signed_in = true;
                }
            }
            WelcomeOp::Reset => {
                if let Err(e) = store::forget(&self.s.path) {
                    eprintln!("welcome: {e}");
                }
                self.info.done = false;
                self.info.skipped.clear();
                self.dismissed = true;
            }
        }
    }

    /// The signed-in target after the timeout, with a notification.
    async fn timed_out(&mut self, bus: &Bus) {
        if sign_in(&*self.s.deps.units, &mut self.started, "timeout").await {
            self.info.signed_in = true;
            bus.publish(Event::Notice {
                summary: "Apps waiting for your sign-in started".into(),
                body: format!(
                    "Neither the vault nor the welcome finished within {} minutes, so {SIGNED_IN} started anyway.",
                    self.s.cfg.signed_in_timeout_min
                ),
            });
        }
    }
}

pub fn run(bus: Bus, s: Setup) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let stored = store::read(&s.path).filter(|st| st.done);
        let (tx, mut results) = mpsc::channel(4);
        let timeout = (s.first && stored.is_none() && s.cfg.signed_in_timeout_min > 0)
            .then(|| Duration::from_secs(u64::from(s.cfg.signed_in_timeout_min) * 60));
        let mut l = Loop {
            info: WelcomeInfo {
                enable: s.cfg.enable,
                done: stored.is_some(),
                skipped: stored.map(|st| st.skipped).unwrap_or_default(),
                checks: checks::pending(&s.cx, &s.cfg.extra),
                ..Default::default()
            },
            s,
            modes: Vec::new(),
            dismissed: false,
            started: false,
            checks: tx,
        };
        l.info.due = l.due();
        bus.publish(Event::slice(l.info.clone()));
        if l.s.first && l.info.done && sign_in(&*l.s.deps.units, &mut l.started, "login").await {
            l.info.signed_in = true;
            bus.publish(Event::slice(l.info.clone()));
        }
        let deadline = Instant::now() + timeout.unwrap_or_default();
        let mut waiting = timeout.is_some();
        loop {
            let before = l.info.clone();
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::Client(ClientMsg::Welcome { op, skipped })) => l.op(&bus, op, skipped).await,
                    Ok(Event::ModesChanged(m)) => l.modes = m,
                    Ok(Event::BoundGlobals(b)) => l.info.keys = keys::step(b.as_ref()),
                    Ok(Event::Slice(sl)) if sl.key() == "polkit" => {
                        l.s.cx.polkit = sl.json().get("enable").and_then(|v| v.as_bool());
                    }
                    Ok(Event::Defaults(d)) => {
                        if let Some(sl) = d.iter().find(|sl| sl.key() == "polkit") {
                            l.s.cx.polkit = sl.json().get("enable").and_then(|v| v.as_bool());
                        }
                    }
                    Ok(_) => continue,
                    Err(RecvError::Lagged(n)) => eprintln!("welcome: bus lagged, skipped {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
                Some(c) = results.recv() => {
                    l.info.checks = c;
                    l.info.checking = false;
                },
                _ = sleep_until(deadline), if waiting => {
                    waiting = false;
                    l.timed_out(&bus).await;
                },
            }
            l.info.due = l.due();
            if l.info != before {
                bus.publish(Event::slice(l.info.clone()));
            }
        }
    }
}

#[cfg(test)]
mod tests;

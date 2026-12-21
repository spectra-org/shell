//! Idle module: turns the shell's idle reports into a dim, a lock request,
//! screens off/on or a suspend, depending on the mode, the active exception
//! modes and whether the laptop runs on its battery.

pub mod feature;
pub use feature::IdleFeature;

mod config;
pub use config::{Battery, Config, IdleMode};

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{IdleInfo, IdleStage, Mode, PowerInfo};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::time::{Instant, sleep_until};

/// How long screens woken without input (a finger on the lock's reader)
/// stay on before the idle stage turns them off again.
pub const WAKE_HOLD: std::time::Duration = std::time::Duration::from_secs(30);

/// Whether idle actions may run now: `timer` always, `context` unless an
/// active mode holds them (`idle.hold`; `except_modes` sets it), `off` never.
pub fn allowed(cfg: &Config, hold: bool) -> bool {
    match cfg.mode {
        IdleMode::Off => false,
        IdleMode::Timer => true,
        IdleMode::Context => !hold,
    }
}

#[derive(Default)]
struct State {
    dim_idle: bool,
    lock_idle: bool,
    screens_idle: bool,
    suspend_idle: bool,
    modes: Vec<Mode>,
    /// `idle.hold` as the active modes resolve it (127).
    hold: bool,
    on_battery: bool,
    dimmed: bool,
    lock_fired: bool,
    suspend_fired: bool,
    /// Whether the screens are off; `None` until known (a restarted daemon
    /// may find them off).
    dpms_off: Option<bool>,
    /// Woken without input (`WakeScreens`, an unlock): on until then
    /// unless input comes.
    woken_until: Option<Instant>,
}

fn info(cfg: &Config, s: &State) -> IdleInfo {
    IdleInfo {
        dimmed: s.dimmed,
        ..cfg.info(s.on_battery)
    }
}

fn evaluate(cfg: &Config, s: &mut State, bus: &Bus) {
    let ok = allowed(cfg, s.hold);
    // Dim and suspend are battery stages: plugging in ends them.
    let dim = s.dim_idle && ok && s.on_battery;
    if dim != s.dimmed {
        s.dimmed = dim;
        bus.publish(Event::Dim(dim.then_some(cfg.battery.dim_percent)));
        bus.publish(Event::slice(info(cfg, s)));
    }
    if s.lock_idle && ok && !s.lock_fired && !s.modes.contains(&Mode::Locked) {
        bus.publish(Event::LockRequest);
        s.lock_fired = true;
    }
    if s.screens_idle && ok && s.dpms_off != Some(true) && s.woken_until.is_none() {
        bus.publish(Event::Dpms(false));
        s.dpms_off = Some(true);
    } else if !s.screens_idle && s.dpms_off == Some(true) {
        bus.publish(Event::Dpms(true));
        s.dpms_off = Some(false);
    }
    if s.suspend_idle && ok && s.on_battery && !s.suspend_fired {
        s.suspend_fired = true;
        bus.publish(Event::Action {
            kind: "launcher.power".into(),
            params: serde_json::json!("suspend"),
            cause: vec!["idle.battery.suspend_after".into()],
        });
    }
}

fn report(cfg: &Config, s: &mut State, stage: IdleStage, idle: bool) {
    match stage {
        IdleStage::Dim => s.dim_idle = idle,
        IdleStage::Lock => {
            s.lock_idle = idle;
            if !idle {
                s.lock_fired = false;
            }
        }
        IdleStage::ScreensOff => {
            s.screens_idle = idle;
            if !idle {
                s.woken_until = None;
            }
            // Unknown (a restart may have left them off): DPMS on
            // is idempotent, so the first `idle:false` sends it.
            if !idle && s.dpms_off.is_none() && cfg.mode != IdleMode::Off {
                s.dpms_off = Some(true);
            }
        }
        IdleStage::Suspend => {
            s.suspend_idle = idle;
            if !idle {
                s.suspend_fired = false;
            }
        }
    }
}

/// Turns on the screens this module turned off, for `WAKE_HOLD` unless
/// input comes; a wake while woken extends it.
fn wake(s: &mut State, bus: &Bus) {
    if s.dpms_off == Some(true) {
        bus.publish(Event::Dpms(true));
        s.dpms_off = Some(false);
        s.woken_until = Some(Instant::now() + WAKE_HOLD);
    } else if s.woken_until.is_some() {
        s.woken_until = Some(Instant::now() + WAKE_HOLD);
    }
}

async fn until(at: Option<Instant>) {
    match at {
        Some(at) => sleep_until(at).await,
        None => std::future::pending().await,
    }
}

pub fn run(bus: Bus, cfg: Config) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut s = State::default();
        bus.publish(Event::slice(info(&cfg, &s)));
        loop {
            let ev = spectra_core::select! {
                ev = rx.recv() => { ev }
                _ = until(s.woken_until) => {
                    s.woken_until = None;
                    evaluate(&cfg, &mut s, &bus);
                    continue;
                }
            };
            match ev {
                Ok(Event::Client(ClientMsg::Idle { stage, idle })) => {
                    report(&cfg, &mut s, stage, idle);
                    evaluate(&cfg, &mut s, &bus);
                }
                // An unlock without input (a finger) wants the screens too.
                Ok(Event::WakeScreens | Event::LockChanged(false)) => wake(&mut s, &bus),
                Ok(Event::ModesChanged(m)) => {
                    s.modes = m;
                    evaluate(&cfg, &mut s, &bus);
                }
                Ok(Event::Settings { feature, values }) if feature == "idle" => {
                    s.hold = spectra_core::reactions::get(&values, "hold", false);
                    evaluate(&cfg, &mut s, &bus);
                }
                Ok(e) => {
                    if let Some(p) = e.part::<PowerInfo>() {
                        let b = p.present && p.on_battery;
                        if b != s.on_battery {
                            s.on_battery = b;
                            bus.publish(Event::slice(info(&cfg, &s)));
                            evaluate(&cfg, &mut s, &bus);
                        }
                    }
                }
                Err(RecvError::Lagged(n)) => eprintln!("idle: bus lagged by {n} events"),
                Err(RecvError::Closed) => return Ok(()),
            }
        }
    }
}

#[cfg(test)]
mod battery_tests;
#[cfg(test)]
mod tests;

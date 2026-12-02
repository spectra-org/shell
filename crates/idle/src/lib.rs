//! Idle module: turns the shell's idle reports into a lock request or
//! screens off/on, depending on the mode and the active exception modes.

pub mod feature;
pub use feature::IdleFeature;

use anyhow::bail;
use serde::Deserialize;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{IdleInfo, IdleStage, Mode};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;

#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum IdleMode {
    /// No idle actions.
    Off,
    /// Lock and screens off after the timeouts, always.
    Timer,
    /// The timer, but not while one of `except_modes` is on.
    Context,
}

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// When idle actions run.
    pub mode: IdleMode,
    /// Minutes idle before the session locks (0-1440, 0 = never).
    pub lock_after_min: u64,
    /// Minutes idle before the screens turn off (0-1440, 0 = never).
    pub screens_off_after_min: u64,
    /// With `mode = "context"`: no idle actions while one of these modes is on.
    pub except_modes: Vec<Mode>,
    /// Apps that ask to stay awake (a playing video, a call) hold the idle actions off.
    pub respect_inhibitors: bool,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            mode: IdleMode::Off,
            lock_after_min: 10,
            screens_off_after_min: 15,
            except_modes: vec![Mode::Gaming, Mode::Sharing],
            respect_inhibitors: true,
        }
    }
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        for (name, v) in [
            ("lock_after_min", self.lock_after_min),
            ("screens_off_after_min", self.screens_off_after_min),
        ] {
            if v > 1440 {
                bail!("idle: {name} must be 0-1440, got {v}");
            }
        }
        Ok(())
    }

    fn info(&self) -> IdleInfo {
        IdleInfo {
            enable: self.mode != IdleMode::Off,
            lock_after_s: self.lock_after_min * 60,
            screens_off_after_s: self.screens_off_after_min * 60,
            respect_inhibitors: self.respect_inhibitors,
        }
    }
}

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
    lock_idle: bool,
    screens_idle: bool,
    modes: Vec<Mode>,
    /// `idle.hold` as the active modes resolve it (127).
    hold: bool,
    lock_fired: bool,
    /// Whether the screens are off; `None` until known (a restarted daemon
    /// may find them off).
    dpms_off: Option<bool>,
}

fn evaluate(cfg: &Config, s: &mut State, bus: &Bus) {
    let ok = allowed(cfg, s.hold);
    if s.lock_idle && ok && !s.lock_fired && !s.modes.contains(&Mode::Locked) {
        bus.publish(Event::LockRequest);
        s.lock_fired = true;
    }
    if s.screens_idle && ok && s.dpms_off != Some(true) {
        bus.publish(Event::Dpms(false));
        s.dpms_off = Some(true);
    } else if !s.screens_idle && s.dpms_off == Some(true) {
        bus.publish(Event::Dpms(true));
        s.dpms_off = Some(false);
    }
}

pub fn run(bus: Bus, cfg: Config) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        bus.publish(Event::slice(cfg.info()));
        let mut s = State::default();
        loop {
            match rx.recv().await {
                Ok(Event::Client(ClientMsg::Idle { stage, idle })) => {
                    match stage {
                        IdleStage::Lock => {
                            s.lock_idle = idle;
                            if !idle {
                                s.lock_fired = false;
                            }
                        }
                        IdleStage::ScreensOff => {
                            s.screens_idle = idle;
                            // Unknown (a restart may have left them off): DPMS on
                            // is idempotent, so the first `idle:false` sends it.
                            if !idle && s.dpms_off.is_none() && cfg.mode != IdleMode::Off {
                                s.dpms_off = Some(true);
                            }
                        }
                    }
                    evaluate(&cfg, &mut s, &bus);
                }
                Ok(Event::ModesChanged(m)) => {
                    s.modes = m;
                    evaluate(&cfg, &mut s, &bus);
                }
                Ok(Event::Settings { feature, values }) if feature == "idle" => {
                    s.hold = spectra_core::reactions::get(&values, "hold", false);
                    evaluate(&cfg, &mut s, &bus);
                }
                Ok(_) => {}
                Err(RecvError::Lagged(n)) => eprintln!("idle: bus lagged by {n} events"),
                Err(RecvError::Closed) => return Ok(()),
            }
        }
    }
}

#[cfg(test)]
mod tests;

//! The power loop: the port's updates become `state.power`, the
//! `PowerChanged` events the rules compare and the warnings; profile
//! requests (the popout, rules) go back through the port.

use std::future::Future;
use std::sync::Arc;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Charge, PowerInfo};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;

use crate::Config;
use crate::port::{Backend, Update};
use crate::warn::{Warner, text};

/// Stops the watcher with the loop (a config reload drops it).
struct Abort(JoinHandle<()>);

impl Drop for Abort {
    fn drop(&mut self) {
        self.0.abort();
    }
}

/// `info` after `u`; the thresholds stay.
pub fn apply(info: &mut PowerInfo, u: Update) {
    match u {
        Update::Battery(b) => {
            info.upower = b.is_some();
            let b = b.unwrap_or_default();
            info.present = b.present;
            info.percent = b.percent.round().clamp(0.0, 100.0) as u8;
            info.charge = b.charge;
            info.on_battery = b.on_battery;
            info.time_left_s = match b.charge {
                Charge::Discharging => b.time_to_empty_s.max(0) as u64,
                Charge::Charging => b.time_to_full_s.max(0) as u64,
                _ => 0,
            };
            info.rate_w = (b.rate_w > 0.0).then_some(b.rate_w);
        }
        Update::Profiles(p) => {
            let p = p.unwrap_or_default();
            info.profile = p.active;
            info.profiles = p.list;
            info.degraded = p.degraded;
        }
        Update::Lid(l) => info.lid_closed = l.unwrap_or(false),
    }
}

pub fn run(
    bus: Bus,
    cfg: Config,
    backend: Arc<dyn Backend>,
    first: bool,
) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut info = PowerInfo {
            low: cfg.low,
            critical: cfg.critical,
            ..Default::default()
        };
        bus.publish(Event::slice(info.clone()));
        if !cfg.enable {
            loop {
                if let Err(RecvError::Closed) = rx.recv().await {
                    return Ok(());
                }
            }
        }
        let (tx, mut updates) = mpsc::unbounded_channel();
        let _watch = Abort(spectra_core::rt::spawn(backend.watch(tx)));
        let mut warner = Warner::new(!first);
        let mut seen = false;
        // The lid as logind last said; a change after the first reading is an event.
        let mut lid: Option<bool> = None;
        loop {
            spectra_core::select! {
                Some(u) = updates.recv() => {
                    if let Update::Lid(Some(closed)) = u {
                        if lid.is_some_and(|was| was != closed) {
                            bus.publish(Event::LidChanged(closed));
                        }
                        lid = Some(closed);
                    }
                    let before = info.clone();
                    apply(&mut info, u);
                    info.battery_mode = cfg.battery_mode.enable && info.present && info.on_battery;
                    if info == before {
                        continue;
                    }
                    bus.publish(Event::slice(info.clone()));
                    bus.publish(Event::PowerChanged {
                        before: seen.then(|| Box::new(before)),
                        now: Box::new(info.clone()),
                    });
                    seen = true;
                    if let Some(level) = warner.step(&info)
                        && cfg.notify
                    {
                        let (summary, body) = text(level, &info);
                        bus.publish(Event::Notice { summary, body });
                    }
                }
                ev = rx.recv() => match ev {
                    Ok(Event::Client(ClientMsg::PowerProfile { profile })) => {
                        set(&bus, &*backend, &info, profile, None);
                    }
                    Ok(Event::Action { kind, params, cause }) if kind == "power.profile" => {
                        let rule = cause.last().cloned().unwrap_or_default();
                        match params.as_str() {
                            Some(p) => set(&bus, &*backend, &info, p.to_string(), Some(rule)),
                            None => failed(&bus, Some(rule), format!("power.profile: not a name: {params}")),
                        }
                    }
                    Ok(_) => {}
                    Err(RecvError::Lagged(n)) => eprintln!("power: bus lagged by {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
            }
        }
    }
}

fn failed(bus: &Bus, rule: Option<String>, error: String) {
    eprintln!("power: {error}");
    if let Some(rule) = rule {
        bus.publish(Event::ActionFailed { rule, error });
    }
}

/// Switches the profile off the loop; `rule`: a rule asked (its failure is
/// reported to the engine).
fn set(bus: &Bus, backend: &dyn Backend, info: &PowerInfo, profile: String, rule: Option<String>) {
    if !info.profiles.contains(&profile) {
        let why = if info.profiles.is_empty() {
            "no power-profiles-daemon".to_string()
        } else {
            format!(
                "no profile {profile:?} (there are {})",
                info.profiles.join(", ")
            )
        };
        return failed(bus, rule, format!("power.profile: {why}"));
    }
    if info.profile == profile {
        return;
    }
    let job = backend.set_profile(profile.clone());
    let bus = bus.clone();
    spectra_core::rt::spawn(async move {
        if let Err(e) = job.await {
            failed(&bus, rule, format!("power.profile {profile}: {e}"));
        }
    });
}

//! `power@1` and the bar's battery item (`indicator@1`) as a daemon node
//! (197), over the same port as the feature. `[power]` comes through
//! config@1: `enable = false` publishes an empty state and reads nothing.

mod battery;
mod item;

use std::sync::Arc;

use serde_json::Value;
use spectra_contracts::indicator;
use spectra_contracts::power::{Action, Battery, Charge, Command, Device, State};
use spectra_core::model::{Charge as CoreCharge, PowerInfo};
use spectra_core::rt::BoxFuture;
use spectra_core::rt::JoinSet;
use spectra_core::rt::sync::mpsc::{self, UnboundedReceiver};
use spectra_router::{NodeHandle, Out, Outcome, patch};

pub use item::items;

use crate::Config;
use crate::port::{self, Backend, Update};
use crate::run::apply;

const POWER: &str = "power@1";
const INDICATOR: &str = "indicator@1";
const CONFIG: &str = "config@1";

/// The router's factory for the `power` node (nodes/power/node.toml).
pub fn factory() -> spectra_router::Factory {
    Arc::new(|h| Box::pin(run(h, Arc::new(crate::dbus::System))))
}

fn charge(c: CoreCharge) -> Charge {
    match c {
        CoreCharge::Charging => Charge::Charging,
        CoreCharge::Discharging => Charge::Discharging,
        CoreCharge::Full => Charge::Full,
        CoreCharge::Pending => Charge::Pending,
        CoreCharge::Unknown => Charge::Unknown,
    }
}

fn battery(d: &port::Device) -> Battery {
    let percent = d.percent.round().clamp(0.0, 100.0) as u8;
    let charge = charge(d.charge);
    Battery {
        device: match d.kind {
            port::DeviceKind::Laptop => Device::Laptop,
            port::DeviceKind::Mouse => Device::Mouse,
            port::DeviceKind::Keyboard => Device::Keyboard,
            port::DeviceKind::Headset => Device::Headset,
            port::DeviceKind::Gamepad => Device::Gamepad,
        },
        name: d.name.clone(),
        percent,
        charge,
        time_left_s: match charge {
            Charge::Discharging => d.time_to_empty_s.max(0) as u64,
            Charge::Charging => d.time_to_full_s.max(0) as u64,
            _ => 0,
        },
    }
}

/// The contract's state from what the port said so far.
pub fn state(info: &PowerInfo, devices: &[port::Device]) -> State {
    let mut s = State {
        upower: info.upower,
        present: info.present,
        percent: info.percent,
        charge: charge(info.charge),
        on_battery: info.on_battery,
        time_left_s: info.time_left_s,
        rate_w: info.rate_w,
        low: info.low,
        critical: info.critical,
        batteries: devices.iter().map(battery).collect(),
        profile: info.profile.clone(),
        profiles: info.profiles.clone(),
        degraded: info.degraded.clone(),
        ..State::default()
    };
    if s.present {
        s.glyph = battery::glyph(&s).into();
        s.level = battery::level(&s);
    }
    s
}

fn empty(cfg: &Config) -> PowerInfo {
    PowerInfo {
        low: cfg.low,
        critical: cfg.critical,
        ..Default::default()
    }
}

/// The port's two watches; they stop when dropped.
struct Watch {
    updates: UnboundedReceiver<Update>,
    devices: UnboundedReceiver<Vec<port::Device>>,
    tasks: [spectra_core::rt::JoinHandle<()>; 2],
}

impl Watch {
    fn start(backend: &dyn Backend) -> Watch {
        let (tx, updates) = mpsc::unbounded_channel();
        let (dtx, devices) = mpsc::unbounded_channel();
        let tasks = [
            spectra_core::rt::spawn(backend.watch(tx)),
            spectra_core::rt::spawn(backend.watch_devices(dtx)),
        ];
        Watch {
            updates,
            devices,
            tasks,
        }
    }
}

impl Drop for Watch {
    fn drop(&mut self) {
        for t in &self.tasks {
            t.abort();
        }
    }
}

/// The next message of the watch, or never without one.
async fn update(w: &mut Option<Watch>) -> Seen {
    let Some(w) = w else {
        return std::future::pending().await;
    };
    // A watch that ended (no such service) stays quiet, the other goes on.
    spectra_core::select! {
        Some(u) = w.updates.recv() => Seen::Update(u),
        Some(d) = w.devices.recv() => Seen::Devices(d),
        else => std::future::pending().await,
    }
}

enum Seen {
    Update(Update),
    Devices(Vec<port::Device>),
}

fn publish(h: &NodeHandle, info: &PowerInfo, devices: &[port::Device]) -> anyhow::Result<()> {
    let s = state(info, devices);
    h.publish(
        INDICATOR,
        serde_json::to_value(indicator::State {
            items: item::items(&s),
        })?,
    );
    h.publish(POWER, serde_json::to_value(s)?);
    Ok(())
}

pub async fn run(h: NodeHandle, backend: Arc<dyn Backend>) -> anyhow::Result<()> {
    h.subscribe(CONFIG);
    let mut cfg = Config::default();
    let mut section = Value::Null;
    let mut info = empty(&cfg);
    let mut devices = Vec::new();
    let mut watch = Some(Watch::start(&*backend));
    // Commands on their way to the bus: (the command's id, its outcome).
    let mut jobs = JoinSet::new();
    publish(&h, &info, &devices)?;
    loop {
        spectra_core::select! {
            seen = update(&mut watch) => {
                match seen {
                    Seen::Update(u) => apply(&mut info, u),
                    Seen::Devices(d) => devices = d,
                }
                publish(&h, &info, &devices)?;
            }
            Some(done) = jobs.join_next() => {
                if let Ok((id, outcome)) = done {
                    h.reply(id, outcome);
                }
                continue;
            }
            m = h.next() => match m {
                Some(Out::Command { id, name, args, .. }) => {
                    match command(&*backend, &info, &name, args) {
                        Ok(job) => {
                            jobs.spawn(async move {
                                let outcome = match job.await {
                                    Ok(()) => Outcome::ok(),
                                    Err(e) => Outcome::err(format!("{e:#}")),
                                };
                                (id, outcome)
                            });
                        }
                        Err(outcome) => h.reply(id, outcome),
                    }
                }
                Some(Out::Snapshot { contract, state, .. }) if contract.to_string() == CONFIG => {
                    section = state;
                }
                Some(Out::Patch { contract, patch: p, .. }) if contract.to_string() == CONFIG => {
                    patch::merge(&mut section, &p);
                }
                Some(_) => continue,
                None => break,
            },
        }
        // A broken or absent section keeps the running settings.
        let Ok(next) = serde_json::from_value::<Config>(section.clone()) else {
            continue;
        };
        if next.enable == cfg.enable && next.low == cfg.low && next.critical == cfg.critical {
            continue;
        }
        cfg = next;
        info.low = cfg.low;
        info.critical = cfg.critical;
        if !cfg.enable {
            watch = None;
            info = empty(&cfg);
            devices = Vec::new();
        } else if watch.is_none() {
            watch = Some(Watch::start(&*backend));
        }
        publish(&h, &info, &devices)?;
    }
    Ok(())
}

/// The command's work on the bus, or its outcome at once.
fn command(
    backend: &dyn Backend,
    info: &PowerInfo,
    name: &str,
    args: Value,
) -> Result<BoxFuture<'static, anyhow::Result<()>>, Outcome> {
    match spectra_router::parse_command::<Command>(name, args) {
        Ok(Command::SetProfile { profile }) => {
            if !info.profiles.contains(&profile) {
                return Err(Outcome::err(if info.profiles.is_empty() {
                    "no power-profiles-daemon".to_string()
                } else {
                    format!("no profile {profile:?}")
                }));
            }
            if info.profile == profile {
                return Err(Outcome::ok());
            }
            Ok(backend.set_profile(profile))
        }
        Ok(Command::Act { action }) => Ok(backend.act(match action {
            Action::Suspend => port::Action::Suspend,
            Action::Hibernate => port::Action::Hibernate,
            Action::PowerOff => port::Action::PowerOff,
            Action::Reboot => port::Action::Reboot,
        })),
        Err(e) => Err(Outcome::err(e)),
    }
}

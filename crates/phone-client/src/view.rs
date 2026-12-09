//! The service's state as Spectra shows it: `state.phone` (devices and their
//! state; the service sends a host no SMS) and `PhoneChanged` for the rules.

use std::collections::BTreeMap;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{
    PhoneBattery, PhoneCan, PhoneCommand, PhoneDevice, PhoneInfo, PhoneNetwork,
};
use spectra_phone_core::model::{Device, Pairing, PhoneState};

#[derive(Default)]
pub(crate) struct View {
    pub enable: bool,
    pub device: String,
    /// The last published state (`None`: nothing yet).
    last: Option<PhoneInfo>,
    /// When each device went out of reach (unix ms), kept across states.
    gone: BTreeMap<String, u64>,
}

impl View {
    pub fn new(enable: bool, device: String) -> Self {
        Self {
            enable,
            device,
            ..Default::default()
        }
    }

    /// Publishes `state` (or, `None`, no service) when it changed.
    pub fn publish(&mut self, bus: &Bus, state: Option<&PhoneState>, now_ms: u64) {
        let devices = state.map(|s| s.devices.as_slice()).unwrap_or_default();
        for d in devices {
            if d.reachable {
                self.gone.remove(&d.id);
            } else if self.was_reachable(&d.id) {
                self.gone.insert(d.id.clone(), now_ms);
            }
        }
        let info = PhoneInfo {
            enable: self.enable,
            available: state.is_some_and(|s| s.available),
            device: self.device.clone(),
            devices: devices
                .iter()
                .map(|d| device(d, self.gone.get(&d.id).copied().unwrap_or(0)))
                .collect(),
        };
        if self.last.as_ref() == Some(&info) {
            return;
        }
        let before = self.last.replace(info.clone());
        bus.publish(Event::slice(info.clone()));
        bus.publish(Event::PhoneChanged {
            before: before.map(Box::new),
            now: Box::new(info),
        });
    }

    fn was_reachable(&self, id: &str) -> bool {
        self.last
            .as_ref()
            .and_then(|l| l.devices.iter().find(|d| d.id == id))
            .is_some_and(|d| d.reachable)
    }
}

fn device(d: &Device, last_seen_ms: u64) -> PhoneDevice {
    PhoneDevice {
        id: d.id.clone(),
        name: d.name.clone(),
        kind: d.kind.clone(),
        reachable: d.reachable,
        paired: d.paired,
        pairing: match d.pairing {
            Pairing::None => "none",
            Pairing::Requested => "requested",
            Pairing::Incoming => "incoming",
        }
        .into(),
        last_seen_ms,
        battery: d.battery.map(|b| PhoneBattery {
            charge: b.charge.min(100),
            charging: b.charging,
        }),
        network: d.network.as_ref().map(|n| PhoneNetwork {
            kind: n.kind.clone(),
            strength: n.strength.min(4),
        }),
        // The command line itself stays with the phone app.
        commands: d
            .commands
            .iter()
            .map(|c| PhoneCommand {
                key: c.key.clone(),
                name: c.name.clone(),
            })
            .collect(),
        can: PhoneCan {
            ping: d.can.ping,
            ring: d.can.ring,
            share: d.can.share,
            sms: d.can.sms,
            commands: d.can.commands,
        },
        unread: d.unread,
        key: d.key.clone(),
    }
}

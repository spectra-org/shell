//! The service's state as Spectra shows it: `state.connect` (devices and their
//! state, in the `[connect] devices` order; the service sends a host no SMS)
//! and `ConnectChanged` for the rules.

use spectra_connect_core::Config;
use spectra_connect_core::config::{Away, BarLook};
use spectra_connect_core::model::{Can, ConnectState, Device, Pairing, order};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{
    ConnectBattery, ConnectCan, ConnectCommand, ConnectDevice, ConnectInfo, ConnectNetwork,
};

#[derive(Default)]
pub(crate) struct View {
    pub enable: bool,
    pub config: Config,
    /// The last published state (`None`: nothing yet).
    last: Option<ConnectInfo>,
}

impl View {
    pub fn new(enable: bool, config: Config) -> Self {
        Self {
            enable,
            config,
            last: None,
        }
    }

    /// Publishes `state` (or, `None`, no service) when it changed.
    pub fn publish(&mut self, bus: &Bus, state: Option<&ConnectState>) {
        let info = self.info(state);
        if self.last.as_ref() == Some(&info) {
            return;
        }
        let before = self.last.replace(info.clone());
        bus.publish(Event::slice(info.clone()));
        bus.publish(Event::ConnectChanged {
            before: before.map(Box::new),
            now: Box::new(info),
        });
    }

    fn info(&self, state: Option<&ConnectState>) -> ConnectInfo {
        let all = state.map(|s| s.devices.as_slice()).unwrap_or_default();
        let listed = order::paired(all, &self.config.devices);
        // The devices the menu opens on: those `[connect] devices` names, else
        // the main device picked at runtime.
        let named: Vec<&Device> = if order::configured(&self.config.devices) {
            let only: Vec<String> = (self.config.devices.iter())
                .filter(|e| e.trim() != "*")
                .cloned()
                .collect();
            order::paired(all, &only)
        } else {
            all.iter().filter(|d| d.main).collect()
        };
        let mut rest: Vec<&Device> = all
            .iter()
            .filter(|d| !listed.iter().any(|l| l.id == d.id))
            .collect();
        rest.sort_by_key(|d| d.name.to_lowercase());
        let devices = listed
            .iter()
            .map(|d| device(d, true, named.iter().any(|n| n.id == d.id)))
            .chain(rest.iter().map(|d| device(d, false, false)))
            .collect();
        ConnectInfo {
            enable: self.enable,
            available: state.is_some_and(|s| s.available),
            look: match self.config.bar.look {
                BarLook::Devices => "devices",
                BarLook::Main => "main",
            }
            .into(),
            away: match self.config.menu.away {
                Away::Show => "show",
                Away::Hide => "hide",
            }
            .into(),
            max_rows: self.config.menu.max_rows,
            devices,
        }
    }
}

fn can(c: &Can) -> ConnectCan {
    ConnectCan {
        ping: c.ping,
        ring: c.ring,
        share: c.share,
        sms: c.sms,
        commands: c.commands,
    }
}

fn device(d: &Device, listed: bool, named: bool) -> ConnectDevice {
    ConnectDevice {
        id: d.id.clone(),
        name: d.name.clone(),
        kind: d.kind.clone(),
        reachable: d.reachable,
        paired: d.paired,
        listed,
        named,
        pairing: match d.pairing {
            Pairing::None => "none",
            Pairing::Requested => "requested",
            Pairing::Incoming => "incoming",
        }
        .into(),
        last_seen_ms: if d.reachable { 0 } else { d.seen.max(0) as u64 },
        battery: d.battery.map(|b| ConnectBattery {
            charge: b.charge.min(100),
            charging: b.charging,
        }),
        last_charge: d
            .last_battery
            .filter(|_| !d.reachable)
            .map(|b| b.charge.min(100)),
        network: d.network.as_ref().map(|n| ConnectNetwork {
            kind: n.kind.clone(),
            strength: n.strength.min(4),
        }),
        // The command line itself stays with the connect app.
        commands: d
            .commands
            .iter()
            .map(|c| ConnectCommand {
                key: c.key.clone(),
                name: c.name.clone(),
            })
            .collect(),
        can: can(&d.can),
        has: can(&d.has),
        unread: d.unread,
        key: d.key.clone(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn dev(id: &str, name: &str, reachable: bool) -> Device {
        Device {
            id: id.into(),
            name: name.into(),
            reachable,
            paired: true,
            ..Default::default()
        }
    }

    #[test]
    fn keeps_the_order_and_marks_the_main_or_configured_devices() {
        let mut state = ConnectState {
            available: true,
            order_set: false,
            decorations: String::new(),
            devices: vec![
                dev("a", "Alpha tab", true),
                dev("w", "Work laptop", true),
                dev("p", "Pixel 8", false),
            ],
        };
        let config = Config {
            devices: vec!["pixel 8".into(), "w".into(), "*".into()],
            ..Default::default()
        };
        let i = View::new(true, config).info(Some(&state));
        let got: Vec<(&str, bool)> = i.devices.iter().map(|d| (d.id.as_str(), d.named)).collect();
        assert_eq!(got, [("p", true), ("w", true), ("a", false)]);

        let i = View::new(true, Config::default()).info(Some(&state));
        assert!(
            i.devices.iter().all(|d| d.listed && !d.named),
            "no main device, \"*\" names none"
        );

        // At runtime: the main device first (also away) and named, then
        // those in reach by name.
        state.devices[2].main = true;
        let i = View::new(true, Config::default()).info(Some(&state));
        let got: Vec<(&str, bool)> = i.devices.iter().map(|d| (d.id.as_str(), d.named)).collect();
        assert_eq!(got, [("p", true), ("a", false), ("w", false)]);
    }
}

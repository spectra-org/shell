use serde::{Deserialize, Serialize};

/// The devices as Spectra sees them (`state.connect`, 170, 175): devices and
/// their state from the connect app (`spectra-connect`), never an SMS.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ConnectInfo {
    /// The connect app is on (installed or enabled).
    pub enable: bool,
    /// The connect app answers and kdeconnectd runs.
    pub available: bool,
    /// `[connect.bar] look`: `devices` (CE2) or `main` (CE1).
    pub look: String,
    /// `[connect.menu] away`: `show` (dimmed, at the end) or `hide`.
    pub away: String,
    /// `[connect.menu] max_rows`: device rows in the menu and the lock.
    pub max_rows: u32,
    /// Known devices: the listed paired ones in the `[connect] devices`
    /// order first, then the rest (strangers, unlisted) by name.
    pub devices: Vec<ConnectDevice>,
}

/// One device kdeconnectd knows.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct ConnectDevice {
    pub id: String,
    pub name: String,
    /// `phone`, `tablet`, `desktop`, `laptop`, `tv` or `unknown`.
    pub kind: String,
    /// Connected now.
    pub reachable: bool,
    pub paired: bool,
    /// Paired and named by `[connect] devices`: shown in the menu and the lock.
    pub listed: bool,
    /// The main device (picked at runtime), or, while `[connect] devices`
    /// names devices, one it names: the menu opens on the first of these in
    /// reach.
    #[serde(default)]
    pub named: bool,
    /// `none`, `requested` (we asked) or `incoming` (the device asks).
    pub pairing: String,
    /// While away: when it was last in reach (unix ms; 0 unknown).
    pub last_seen_ms: u64,
    pub battery: Option<ConnectBattery>,
    /// While away: the charge it last said.
    pub last_charge: Option<u8>,
    pub network: Option<ConnectNetwork>,
    /// The device's own commands (KDE Connect's run commands).
    pub commands: Vec<ConnectCommand>,
    /// What works now (its plugins loaded).
    pub can: ConnectCan,
    /// What it does once in reach (its supported plugins).
    pub has: ConnectCan,
    /// Conversations with an unread newest message (a count only).
    pub unread: u32,
    /// The verification key while a pairing is in progress, else empty.
    pub key: String,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ConnectBattery {
    /// 0-100.
    pub charge: u8,
    pub charging: bool,
}

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ConnectNetwork {
    /// `5G`, `LTE`, … as the phone says.
    pub kind: String,
    /// 0-4 bars.
    pub strength: u8,
}

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ConnectCommand {
    pub key: String,
    pub name: String,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ConnectCan {
    pub ping: bool,
    pub ring: bool,
    pub share: bool,
    pub sms: bool,
    pub commands: bool,
}

impl Default for ConnectInfo {
    fn default() -> Self {
        Self {
            enable: false,
            available: false,
            look: "devices".into(),
            away: "show".into(),
            max_rows: 6,
            devices: Vec::new(),
        }
    }
}

impl ConnectDevice {
    /// Its charge while in reach and it says one.
    pub fn charge(&self) -> Option<u8> {
        self.battery.filter(|_| self.reachable).map(|b| b.charge)
    }

    /// `q` is its id or its name (any case).
    pub fn is(&self, q: &str) -> bool {
        let q = q.trim();
        self.id == q || self.name.eq_ignore_ascii_case(q)
    }
}

impl ConnectInfo {
    /// The listed paired devices, in the order.
    pub fn listed(&self) -> impl Iterator<Item = &ConnectDevice> {
        self.devices.iter().filter(|d| d.paired && d.listed)
    }

    /// The first listed device in reach, else the first listed one (CE1's
    /// glyph, the rules' data).
    pub fn main(&self) -> Option<&ConnectDevice> {
        self.listed()
            .find(|d| d.reachable)
            .or_else(|| self.listed().next())
    }

    /// The listed device `q` names (an id or a name).
    pub fn device(&self, q: &str) -> Option<&ConnectDevice> {
        self.listed().find(|d| d.is(q))
    }

    /// `device` (None: any listed device) is paired and in reach.
    pub fn connected(&self, device: Option<&str>) -> bool {
        match device {
            Some(q) => self.device(q).is_some_and(|d| d.reachable),
            None => self.listed().any(|d| d.reachable),
        }
    }

    /// The listed devices in reach that say a charge, with it.
    pub fn charges(&self) -> impl Iterator<Item = (&ConnectDevice, u8)> {
        self.listed().filter_map(|d| d.charge().map(|c| (d, c)))
    }
}

crate::part!(ConnectInfo = "connect");

/// What a `connect` message asks the connect app to do.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ConnectOp {
    /// A notification on the device.
    Ping,
    /// Find my phone: it rings.
    Ring,
    /// Send a file (a path or `file://` URL) or a link (`arg`).
    Share,
    /// Run one of the device's commands (`arg`: its key or name).
    Run,
    /// Ask the device to pair (one not paired yet).
    Pair,
    /// Accept the device's pairing request.
    Accept,
    /// Reject it (or cancel ours).
    Reject,
    /// Forget a paired device (both sides).
    Unpair,
    /// Look for devices in reach again.
    Refresh,
    /// The connect window on the device's Messages page.
    Messages,
    /// The connect window on the device (`arg`: a page, empty as it is).
    Open,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn dev(id: &str, paired: bool, reachable: bool) -> ConnectDevice {
        ConnectDevice {
            id: id.into(),
            name: id.to_uppercase(),
            paired,
            listed: paired,
            reachable,
            ..Default::default()
        }
    }

    #[test]
    fn main_is_the_first_listed_in_reach_then_the_first_listed() {
        let mut p = ConnectInfo {
            devices: vec![
                dev("a", true, false),
                dev("b", true, true),
                dev("c", false, true),
            ],
            ..Default::default()
        };
        assert_eq!(p.main().unwrap().id, "b");
        assert!(p.connected(None));
        assert!(!p.connected(Some("a")) && p.connected(Some("B")));
        assert!(!p.connected(Some("c")), "a stranger is not connected");
        p.devices[1].listed = false;
        assert_eq!(p.main().unwrap().id, "a", "unlisted: left out");
        assert!(!p.connected(None));
        assert_eq!(ConnectInfo::default().main(), None);
    }

    #[test]
    fn charges_only_in_reach() {
        let mut p = ConnectInfo {
            devices: vec![dev("a", true, true), dev("b", true, false)],
            ..Default::default()
        };
        assert_eq!(p.charges().count(), 0);
        for d in &mut p.devices {
            d.battery = Some(ConnectBattery {
                charge: 40,
                charging: false,
            });
        }
        let c: Vec<_> = p.charges().map(|(d, c)| (d.id.as_str(), c)).collect();
        assert_eq!(c, [("a", 40)]);
    }
}

use serde::{Deserialize, Serialize};

/// The phones as Spectra sees them (`state.phone`, 170): devices and their
/// state from the phone app (`spectra-phone`), never an SMS.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct PhoneInfo {
    /// The phone app is on (installed or enabled).
    pub enable: bool,
    /// The phone app answers and kdeconnectd runs.
    pub available: bool,
    /// `[phone] device`: the phone the bar, the lock and the launcher use
    /// (its name or id); empty: the first paired one in reach.
    pub device: String,
    /// Known devices: paired ones and ones in reach.
    pub devices: Vec<PhoneDevice>,
}

/// One device kdeconnectd knows.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct PhoneDevice {
    pub id: String,
    pub name: String,
    /// `phone`, `tablet`, `desktop`, `laptop`, `tv` or `unknown`.
    pub kind: String,
    /// Connected now.
    pub reachable: bool,
    pub paired: bool,
    /// `none`, `requested` (we asked) or `incoming` (the phone asks).
    pub pairing: String,
    /// When it went out of reach (unix ms), as this daemon saw it; 0
    /// unknown or in reach.
    pub last_seen_ms: u64,
    pub battery: Option<PhoneBattery>,
    pub network: Option<PhoneNetwork>,
    /// The phone's own commands (KDE Connect's run commands).
    pub commands: Vec<PhoneCommand>,
    /// What works now (its plugins loaded).
    pub can: PhoneCan,
    /// Conversations with an unread newest message (a count only).
    pub unread: u32,
    /// The verification key while a pairing is in progress, else empty.
    pub key: String,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct PhoneBattery {
    /// 0-100.
    pub charge: u8,
    pub charging: bool,
}

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct PhoneNetwork {
    /// `5G`, `LTE`, … as the phone says.
    pub kind: String,
    /// 0-4 bars.
    pub strength: u8,
}

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct PhoneCommand {
    pub key: String,
    pub name: String,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct PhoneCan {
    pub ping: bool,
    pub ring: bool,
    pub share: bool,
    pub sms: bool,
    pub commands: bool,
}

impl PhoneInfo {
    /// The phone Spectra shows: `device` (an id or a name, any case) when
    /// set and known, else the first paired one in reach, else the first
    /// paired one.
    pub fn main(&self) -> Option<&PhoneDevice> {
        let want = self.device.trim();
        if !want.is_empty()
            && let Some(d) = self
                .devices
                .iter()
                .find(|d| d.id == want || d.name.eq_ignore_ascii_case(want))
        {
            return Some(d);
        }
        let paired = || self.devices.iter().filter(|d| d.paired);
        paired().find(|d| d.reachable).or_else(|| paired().next())
    }

    /// The main phone is paired and in reach.
    pub fn connected(&self) -> bool {
        self.main().is_some_and(|d| d.paired && d.reachable)
    }

    /// The main phone's charge while it is in reach and says one.
    pub fn charge(&self) -> Option<u8> {
        self.main()
            .filter(|d| d.reachable)
            .and_then(|d| d.battery)
            .map(|b| b.charge)
    }
}

crate::part!(PhoneInfo = "phone");

/// What a `phone` message asks the phone app to do.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PhoneOp {
    /// A notification on the phone.
    Ping,
    /// Find my phone: it rings.
    Ring,
    /// Send a file (a path or `file://` URL) or a link (`arg`).
    Share,
    /// Run one of the phone's commands (`arg`: its key or name).
    Run,
    /// Ask the device to pair (one not paired yet).
    Pair,
    /// Accept the phone's pairing request.
    Accept,
    /// Reject it (or cancel ours).
    Reject,
    /// Open the phone app's messages window.
    Messages,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn dev(id: &str, paired: bool, reachable: bool) -> PhoneDevice {
        PhoneDevice {
            id: id.into(),
            name: id.to_uppercase(),
            paired,
            reachable,
            ..Default::default()
        }
    }

    #[test]
    fn main_is_the_configured_then_the_first_paired_in_reach() {
        let mut p = PhoneInfo {
            devices: vec![
                dev("a", true, false),
                dev("b", true, true),
                dev("c", false, true),
            ],
            ..Default::default()
        };
        assert_eq!(p.main().unwrap().id, "b");
        assert!(p.connected());
        p.device = "a".into();
        assert_eq!(p.main().unwrap().id, "a");
        assert!(!p.connected());
        p.device = "c".into();
        assert_eq!(p.main().unwrap().id, "c", "by name or id, paired or not");
        p.device = "nope".into();
        assert_eq!(p.main().unwrap().id, "b");
        p.devices[1].reachable = false;
        assert_eq!(p.main().unwrap().id, "a", "else the first paired");
        assert_eq!(PhoneInfo::default().main(), None);
    }

    #[test]
    fn charge_only_in_reach() {
        let mut p = PhoneInfo {
            devices: vec![dev("a", true, true)],
            ..Default::default()
        };
        assert_eq!(p.charge(), None);
        p.devices[0].battery = Some(PhoneBattery {
            charge: 40,
            charging: false,
        });
        assert_eq!(p.charge(), Some(40));
        p.devices[0].reachable = false;
        assert_eq!(p.charge(), None);
    }
}

//! Power rows: lock, suspend, hibernate, log out, reboot, shut down,
//! reboot to firmware. Lock and log out are the shell's by default (Spectra's
//! own lock; Hyprland's exit dispatch), the rest run through systemd/logind.

use serde::Deserialize;

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum PowerAction {
    Lock,
    Suspend,
    Hibernate,
    Logout,
    Reboot,
    Shutdown,
    Firmware,
}

/// What logind allows (CanHibernate, CanRebootToFirmwareSetup: "yes" or
/// "challenge"). Unknown counts as no: the row is left out.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct PowerAvail {
    pub hibernate: bool,
    pub firmware: bool,
}

pub struct Row {
    pub name: &'static str,
    pub description: &'static str,
    pub icon: &'static str,
    pub keywords: &'static [&'static str],
}

impl PowerAction {
    pub fn key(self) -> &'static str {
        match self {
            Self::Lock => "lock",
            Self::Suspend => "suspend",
            Self::Hibernate => "hibernate",
            Self::Logout => "logout",
            Self::Reboot => "reboot",
            Self::Shutdown => "shutdown",
            Self::Firmware => "firmware",
        }
    }

    pub fn id(self) -> String {
        format!("power.{}", self.key())
    }

    pub fn from_id(id: &str) -> Option<Self> {
        let key = id.strip_prefix("power.")?;
        Self::all().into_iter().find(|a| a.key() == key)
    }

    pub fn all() -> [Self; 7] {
        use PowerAction::*;
        [Lock, Suspend, Hibernate, Logout, Reboot, Shutdown, Firmware]
    }

    pub fn available(self, avail: PowerAvail) -> bool {
        match self {
            Self::Hibernate => avail.hibernate,
            Self::Firmware => avail.firmware,
            _ => true,
        }
    }

    /// The default argv; None: the shell does it (lock, log out).
    pub fn default_command(self) -> Option<Vec<String>> {
        let args: &[&str] = match self {
            Self::Lock | Self::Logout => return None,
            Self::Suspend => &["systemctl", "suspend"],
            Self::Hibernate => &["systemctl", "hibernate"],
            Self::Reboot => &["systemctl", "reboot"],
            Self::Shutdown => &["systemctl", "poweroff"],
            Self::Firmware => &["systemctl", "reboot", "--firmware-setup"],
        };
        Some(args.iter().map(|s| s.to_string()).collect())
    }

    pub fn row(self) -> Row {
        let (name, description, icon, keywords): (_, _, _, &'static [&'static str]) = match self {
            Self::Lock => ("Lock", "Lock the screen", "lock", &["screen"]),
            Self::Suspend => (
                "Suspend",
                "Sleep, wake with a key",
                "bedtime",
                &["sleep", "standby"],
            ),
            Self::Hibernate => (
                "Hibernate",
                "Save to disk and power off",
                "ac_unit",
                &["sleep"],
            ),
            Self::Logout => (
                "Log out",
                "End the Hyprland session",
                "logout",
                &["exit", "sign out", "session"],
            ),
            Self::Reboot => (
                "Reboot",
                "Restart the computer",
                "restart_alt",
                &["restart"],
            ),
            Self::Shutdown => (
                "Shut down",
                "Power off",
                "power_settings_new",
                &["poweroff", "power off", "halt"],
            ),
            Self::Firmware => (
                "Reboot to firmware",
                "Restart into the UEFI setup",
                "memory",
                &["bios", "uefi", "restart"],
            ),
        };
        Row {
            name,
            description,
            icon,
            keywords,
        }
    }
}

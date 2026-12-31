//! The fake logind: the lid, the session's SetBrightness and the power
//! actions, which only log.

pub struct Login {
    pub lid: bool,
}

#[zbus::interface(name = "org.freedesktop.login1.Manager")]
impl Login {
    #[zbus(property)]
    fn lid_closed(&self) -> bool {
        self.lid
    }
    #[zbus(property)]
    fn docked(&self) -> bool {
        false
    }
    fn suspend(&self, _interactive: bool) {
        eprintln!("fake-radios: logind Suspend");
    }
    fn hibernate(&self, _interactive: bool) {
        eprintln!("fake-radios: logind Hibernate");
    }
    fn power_off(&self, _interactive: bool) {
        eprintln!("fake-radios: logind PowerOff");
    }
    fn reboot(&self, _interactive: bool) {
        eprintln!("fake-radios: logind Reboot");
    }
}

pub struct Session;

#[zbus::interface(name = "org.freedesktop.login1.Session")]
impl Session {
    fn set_brightness(&self, subsystem: String, name: String, value: u32) {
        eprintln!("fake-radios: SetBrightness {subsystem} {name} {value}");
    }
}

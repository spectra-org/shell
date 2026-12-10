//! The fake logind: the lid and the session's SetBrightness.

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
}

pub struct Session;

#[zbus::interface(name = "org.freedesktop.login1.Session")]
impl Session {
    fn set_brightness(&self, subsystem: String, name: String, value: u32) {
        eprintln!("fake-radios: SetBrightness {subsystem} {name} {value}");
    }
}

//! The fake NetworkManager: one Wi-Fi card, three networks, one saved.

use std::collections::HashMap;

use zbus::{ObjectPath, OwnedObjectPath, OwnedVariant};

use super::path;

pub const NM: &str = "/org/freedesktop/NetworkManager";
pub const NM_DEV: &str = "/org/freedesktop/NetworkManager/Devices/1";
pub const NM_SAVED: &str = "/org/freedesktop/NetworkManager/Settings/1";
pub const NM_ACTIVE: &str = "/org/freedesktop/NetworkManager/ActiveConnection/1";
pub const APS: [(&str, u8, bool); 3] = [
    ("Home-5G", 82, true),
    ("Café Guest", 48, false),
    ("Neighbour-5G", 61, true),
];

pub fn ap_path(i: usize) -> String {
    format!("/org/freedesktop/NetworkManager/AccessPoint/{}", i + 1)
}

pub struct Manager {
    pub wifi: bool,
}

#[zbus::interface(name = "org.freedesktop.NetworkManager")]
impl Manager {
    fn get_all_devices(&self) -> Vec<OwnedObjectPath> {
        vec![path(NM_DEV)]
    }
    fn get_devices(&self) -> Vec<OwnedObjectPath> {
        vec![path(NM_DEV)]
    }
    fn check_connectivity(&self) -> u32 {
        4
    }
    fn add_and_activate_connection(
        &self,
        settings: HashMap<String, HashMap<String, OwnedVariant>>,
        _device: ObjectPath<'_>,
        _ap: ObjectPath<'_>,
    ) -> zbus::fdo::Result<(OwnedObjectPath, OwnedObjectPath)> {
        // The secret is never printed: only that one came and, with
        // FAKE_RADIOS_EXPECT_PSK set, whether it is that one.
        let psk = settings
            .get("802-11-wireless-security")
            .and_then(|s| s.get("psk"))
            .and_then(|v| String::try_from(v.try_clone().ok()?).ok());
        let check = match (std::env::var("FAKE_RADIOS_EXPECT_PSK").ok(), psk) {
            (Some(want), Some(got)) if want == got => ", it matches",
            (Some(_), Some(_)) => ", it differs",
            (_, None) => ", none in the settings",
            (None, Some(_)) => "",
        };
        eprintln!("fake-radios: AddAndActivateConnection (a secret was given{check})");
        Err(zbus::fdo::Error::Failed("fake: no real network".into()))
    }
    fn activate_connection(
        &self,
        _c: ObjectPath<'_>,
        _d: ObjectPath<'_>,
        _s: ObjectPath<'_>,
    ) -> OwnedObjectPath {
        eprintln!("fake-radios: ActivateConnection");
        path(NM_ACTIVE)
    }
    #[zbus(property)]
    fn wireless_enabled(&self) -> bool {
        self.wifi
    }
    #[zbus(property)]
    fn set_wireless_enabled(&mut self, on: bool) {
        eprintln!("fake-radios: Wi-Fi {}", if on { "on" } else { "off" });
        self.wifi = on;
    }
    #[zbus(property)]
    fn wireless_hardware_enabled(&self) -> bool {
        true
    }
    #[zbus(property)]
    fn connectivity(&self) -> u32 {
        4
    }
    #[zbus(property)]
    fn connectivity_check_available(&self) -> bool {
        true
    }
    #[zbus(property)]
    fn connectivity_check_enabled(&self) -> bool {
        true
    }
    #[zbus(property)]
    fn devices(&self) -> Vec<OwnedObjectPath> {
        vec![path(NM_DEV)]
    }
}

pub struct Device;

#[zbus::interface(name = "org.freedesktop.NetworkManager.Device")]
impl Device {
    fn disconnect(&self) {
        eprintln!("fake-radios: Disconnect");
    }
    #[zbus(property)]
    fn device_type(&self) -> u32 {
        2
    }
    #[zbus(property)]
    fn interface(&self) -> String {
        "wlan0".into()
    }
    #[zbus(property)]
    fn hw_address(&self) -> String {
        "02:00:00:00:00:01".into()
    }
    #[zbus(property)]
    fn managed(&self) -> bool {
        true
    }
    #[zbus(property)]
    fn state(&self) -> u32 {
        100
    }
    #[zbus(property)]
    fn autoconnect(&self) -> bool {
        true
    }
    #[zbus(property)]
    fn available_connections(&self) -> Vec<OwnedObjectPath> {
        vec![path(NM_SAVED)]
    }
    #[zbus(property)]
    fn active_connection(&self) -> OwnedObjectPath {
        path(NM_ACTIVE)
    }
    #[zbus(property)]
    fn interface_flags(&self) -> u32 {
        0x10001
    }
}

pub struct Wireless;

#[zbus::interface(name = "org.freedesktop.NetworkManager.Device.Wireless")]
impl Wireless {
    fn get_all_access_points(&self) -> Vec<OwnedObjectPath> {
        (0..APS.len()).map(|i| path(&ap_path(i))).collect()
    }
    fn get_access_points(&self) -> Vec<OwnedObjectPath> {
        self.get_all_access_points()
    }
    fn request_scan(&self, _o: HashMap<String, OwnedVariant>) {
        eprintln!("fake-radios: RequestScan");
    }
    #[zbus(property)]
    fn access_points(&self) -> Vec<OwnedObjectPath> {
        self.get_all_access_points()
    }
    #[zbus(property)]
    fn last_scan(&self) -> i64 {
        1
    }
    #[zbus(property)]
    fn wireless_capabilities(&self) -> u32 {
        0xfff
    }
    #[zbus(property)]
    fn active_access_point(&self) -> OwnedObjectPath {
        path(&ap_path(0))
    }
    #[zbus(property)]
    fn mode(&self) -> u32 {
        2
    }
}

pub struct Ap(pub usize);

#[zbus::interface(name = "org.freedesktop.NetworkManager.AccessPoint")]
impl Ap {
    #[zbus(property)]
    fn ssid(&self) -> Vec<u8> {
        APS[self.0].0.as_bytes().to_vec()
    }
    #[zbus(property)]
    fn strength(&self) -> u8 {
        APS[self.0].1
    }
    #[zbus(property)]
    fn flags(&self) -> u32 {
        u32::from(APS[self.0].2)
    }
    #[zbus(property)]
    fn wpa_flags(&self) -> u32 {
        0
    }
    #[zbus(property)]
    fn rsn_flags(&self) -> u32 {
        if APS[self.0].2 { 0x100 | 0x8 | 0x80 } else { 0 }
    }
    #[zbus(property)]
    fn mode(&self) -> u32 {
        2
    }
}

pub struct Saved;

#[zbus::interface(name = "org.freedesktop.NetworkManager.Settings.Connection")]
impl Saved {
    fn get_settings(&self) -> HashMap<String, HashMap<String, OwnedVariant>> {
        let v = |s: zbus::Variant<'_>| OwnedVariant::try_from(s).expect("a value");
        HashMap::from([
            (
                "connection".to_string(),
                HashMap::from([
                    ("id".to_string(), v("Home-5G".into())),
                    ("type".to_string(), v("802-11-wireless".into())),
                    ("uuid".to_string(), v("0000-fake".into())),
                ]),
            ),
            (
                "802-11-wireless".to_string(),
                HashMap::from([("ssid".to_string(), v(b"Home-5G".to_vec().into()))]),
            ),
            (
                "802-11-wireless-security".to_string(),
                HashMap::from([("key-mgmt".to_string(), v("wpa-psk".into()))]),
            ),
        ])
    }
    fn delete(&self) {
        eprintln!("fake-radios: forget Home-5G");
    }
}

pub struct Active;

#[zbus::interface(name = "org.freedesktop.NetworkManager.Connection.Active")]
impl Active {
    #[zbus(property)]
    fn connection(&self) -> OwnedObjectPath {
        path(NM_SAVED)
    }
    #[zbus(property)]
    fn state(&self) -> u32 {
        2
    }
}

//! rfkill's events (linux/rfkill.h, the 8-byte v1 layout) and what they
//! add up to; `dev.rs` reads and writes the device.

mod dev;

pub use dev::{Device, block, path};

use std::collections::BTreeMap;

use spectra_core::model::RadioBlock;

/// The radios Spectra shows; the rest (UWB, WWAN, GPS, ...) count only for
/// airplane mode's "everything".
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Wlan,
    Bluetooth,
    Other,
}

impl Kind {
    fn code(self) -> u8 {
        match self {
            Kind::Wlan => 1,
            Kind::Bluetooth => 2,
            Kind::Other => 0,
        }
    }

    fn of(code: u8) -> Kind {
        match code {
            1 => Kind::Wlan,
            2 => Kind::Bluetooth,
            _ => Kind::Other,
        }
    }

    pub fn parse(name: &str) -> Option<Kind> {
        match name {
            "wifi" | "wlan" => Some(Kind::Wlan),
            "bluetooth" => Some(Kind::Bluetooth),
            _ => None,
        }
    }
}

/// One rfkill switch (a radio).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Switch {
    pub idx: u32,
    pub kind: Kind,
    pub soft: bool,
    pub hard: bool,
}

const OP_ADD: u8 = 0;
const OP_DEL: u8 = 1;
const OP_CHANGE: u8 = 2;
const OP_CHANGE_ALL: u8 = 3;
pub const EVENT_SIZE: usize = 8;

/// The switches by index, kept up to date event by event.
#[derive(Default)]
pub struct Switches(BTreeMap<u32, Switch>);

impl Switches {
    /// Applies one event; false for a short or unknown one.
    pub fn apply(&mut self, ev: &[u8]) -> bool {
        let Some(b) = ev.get(..EVENT_SIZE) else {
            return false;
        };
        let s = Switch {
            idx: u32::from_ne_bytes([b[0], b[1], b[2], b[3]]),
            kind: Kind::of(b[4]),
            soft: b[6] != 0,
            hard: b[7] != 0,
        };
        match b[5] {
            OP_ADD | OP_CHANGE => {
                self.0.insert(s.idx, s);
            }
            OP_DEL => {
                self.0.remove(&s.idx);
            }
            _ => return false,
        }
        true
    }

    pub fn list(&self) -> Vec<Switch> {
        self.0.values().copied().collect()
    }
}

/// The CHANGE_ALL event that soft-blocks (or unblocks) `kind` (`None`: all).
pub fn change_all(kind: Option<Kind>, blocked: bool) -> [u8; EVENT_SIZE] {
    let code = kind.map_or(0, Kind::code);
    [0, 0, 0, 0, code, OP_CHANGE_ALL, u8::from(blocked), 0]
}

/// One kind's switches summed up.
pub fn block_of(list: &[Switch], kind: Kind) -> RadioBlock {
    let of: Vec<&Switch> = list.iter().filter(|s| s.kind == kind).collect();
    RadioBlock {
        present: !of.is_empty(),
        soft: of.iter().any(|s| s.soft),
        hard: of.iter().any(|s| s.hard),
    }
}

/// Every switch there is soft-blocked (none: false).
pub fn all_soft(list: &[Switch]) -> bool {
    !list.is_empty() && list.iter().all(|s| s.soft)
}

/// No switch is soft-blocked.
pub fn none_soft(list: &[Switch]) -> bool {
    !list.iter().any(|s| s.soft)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ev(idx: u32, kind: u8, op: u8, soft: u8, hard: u8) -> Vec<u8> {
        let mut v = idx.to_ne_bytes().to_vec();
        v.extend([kind, op, soft, hard]);
        v
    }

    #[test]
    fn events_add_change_and_remove_switches() {
        let mut s = Switches::default();
        assert!(s.apply(&ev(0, 1, OP_ADD, 0, 0)));
        assert!(s.apply(&ev(1, 2, OP_ADD, 0, 1)));
        // The v2 layout's extra byte is ignored.
        assert!(s.apply(&[ev(0, 1, OP_CHANGE, 1, 0), vec![0]].concat()));
        let l = s.list();
        assert_eq!(
            block_of(&l, Kind::Wlan),
            RadioBlock {
                present: true,
                soft: true,
                hard: false
            }
        );
        assert!(block_of(&l, Kind::Bluetooth).hard);
        assert!(!all_soft(&l));
        assert!(s.apply(&ev(1, 2, OP_DEL, 0, 0)));
        assert!(all_soft(&s.list()));
        assert!(!s.apply(&[1, 2, 3]));
        assert!(!s.apply(&ev(3, 1, 9, 0, 0)));
    }

    #[test]
    fn change_all_layout() {
        assert_eq!(change_all(None, true), [0, 0, 0, 0, 0, 3, 1, 0]);
        assert_eq!(
            change_all(Some(Kind::Wlan), false),
            [0, 0, 0, 0, 1, 3, 0, 0]
        );
        assert_eq!(Kind::parse("wifi"), Some(Kind::Wlan));
        assert_eq!(Kind::parse("nfc"), None);
    }
}

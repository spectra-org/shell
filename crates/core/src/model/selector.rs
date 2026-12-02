//! Monitor selectors: how the config and remembered choices name a monitor.
//! Connector names ("DP-2") change with ports and cables, so a selector can
//! also name a role or the monitor itself (make, model, serial, description).

use super::Monitor;

/// A role a monitor plays; `crates/monitors` resolves them into `Roles`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Role {
    /// `main` (or `primary`): `[monitors] main`, else the largest.
    Main,
    Comms,
    Media,
    /// The largest monitor other than main.
    Secondary,
    /// The nearest monitor left of main.
    LeftOfMain,
    /// The nearest monitor right of main.
    RightOfMain,
    Leftmost,
    Rightmost,
}

impl Role {
    pub fn parse(s: &str) -> Option<Role> {
        Some(match s {
            "main" | "primary" => Role::Main,
            "comms" => Role::Comms,
            "media" => Role::Media,
            "secondary" => Role::Secondary,
            "left-of-main" => Role::LeftOfMain,
            "right-of-main" => Role::RightOfMain,
            "leftmost" => Role::Leftmost,
            "rightmost" => Role::Rightmost,
            _ => return None,
        })
    }
}

/// A parsed monitor spec.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Selector<'a> {
    Role(Role),
    /// `make:<make>`, exact (case-insensitive).
    Make(&'a str),
    /// `model:<model>`, exact (case-insensitive).
    Model(&'a str),
    /// `serial:<serial>`, exact (case-insensitive).
    Serial(&'a str),
    /// `desc:<start of the description>`.
    Desc(&'a str),
    /// Anything else: a connector name, exact.
    Port(&'a str),
}

impl<'a> Selector<'a> {
    pub fn parse(spec: &'a str) -> Selector<'a> {
        if let Some(r) = Role::parse(spec) {
            return Selector::Role(r);
        }
        for (prefix, make) in [
            ("make:", Selector::Make as fn(&'a str) -> Selector<'a>),
            ("model:", Selector::Model),
            ("serial:", Selector::Serial),
            ("desc:", Selector::Desc),
        ] {
            if let Some(rest) = spec.strip_prefix(prefix) {
                return make(rest.trim());
            }
        }
        Selector::Port(spec)
    }

    /// Does it name `m` by itself (roles need `Roles`: false here)?
    pub fn names(&self, m: &Monitor) -> bool {
        let same = |a: &str, b: &str| !b.is_empty() && a.eq_ignore_ascii_case(b);
        match *self {
            Selector::Role(_) => false,
            Selector::Make(v) => same(&m.make, v),
            Selector::Model(v) => same(&m.model, v),
            Selector::Serial(v) => same(&m.serial, v),
            Selector::Desc(v) => !v.is_empty() && m.description.starts_with(v),
            Selector::Port(v) => m.name == v,
        }
    }
}

/// The selector remembered for a pick of `m`: its serial, else its whole
/// description, when no other monitor in `all` shares it; else the connector.
pub fn stable_selector(m: &Monitor, all: &[Monitor]) -> String {
    let unique = |f: fn(&Monitor) -> &str| {
        let v = f(m);
        !v.is_empty() && all.iter().filter(|o| f(o) == v).count() <= 1
    };
    if unique(|o| o.serial.as_str()) {
        format!("serial:{}", m.serial)
    } else if unique(|o| o.description.as_str()) {
        format!("desc:{}", m.description)
    } else {
        m.name.clone()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn mon(name: &str, make: &str, model: &str, serial: &str) -> Monitor {
        Monitor {
            name: name.into(),
            make: make.into(),
            model: model.into(),
            serial: serial.into(),
            description: [make, model, serial]
                .iter()
                .filter(|s| !s.is_empty())
                .copied()
                .collect::<Vec<_>>()
                .join(" "),
            ..Monitor::default()
        }
    }

    #[test]
    fn parse_kinds() {
        assert_eq!(Selector::parse("primary"), Selector::Role(Role::Main));
        assert_eq!(
            Selector::parse("left-of-main"),
            Selector::Role(Role::LeftOfMain)
        );
        assert_eq!(Selector::parse("model: CQ27G4"), Selector::Model("CQ27G4"));
        assert_eq!(Selector::parse("serial:0x3"), Selector::Serial("0x3"));
        assert_eq!(Selector::parse("desc:AOC"), Selector::Desc("AOC"));
        assert_eq!(Selector::parse("DP-2"), Selector::Port("DP-2"));
    }

    #[test]
    fn names_monitor() {
        let m = mon("DP-2", "AOC", "CQ27G4", "0x0002");
        for s in [
            "DP-2",
            "make:aoc",
            "model:CQ27G4",
            "serial:0x0002",
            "desc:AOC CQ",
        ] {
            assert!(Selector::parse(s).names(&m), "{s}");
        }
        for s in [
            "DP-1",
            "make:Dell",
            "serial:",
            "desc:",
            "main",
            "model:CQ27",
        ] {
            assert!(!Selector::parse(s).names(&m), "{s}");
        }
    }

    #[test]
    fn stable_prefers_serial_then_desc_then_port() {
        let a = mon("DP-2", "AOC", "CQ27G4", "0x2");
        let b = mon("DP-3", "AOC", "CQ27G4", "0x3");
        assert_eq!(stable_selector(&a, &[a.clone(), b.clone()]), "serial:0x2");
        let a = mon("DP-2", "AOC", "CQ27G4", "");
        let c = mon("DP-1", "AOC", "U34", "");
        assert_eq!(
            stable_selector(&a, &[a.clone(), c.clone()]),
            "desc:AOC CQ27G4"
        );
        let b = mon("DP-3", "AOC", "CQ27G4", "");
        assert_eq!(stable_selector(&a, &[a.clone(), b]), "DP-2");
        let bare = mon("HDMI-A-1", "", "", "");
        assert_eq!(
            stable_selector(&bare, std::slice::from_ref(&bare)),
            "HDMI-A-1"
        );
    }
}

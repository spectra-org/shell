use std::collections::BTreeMap;

use crate::Config;
use spectra_core::model::{Monitor, Roles};

/// Name of the matching monitor with the smallest `x` (no roles).
pub fn find(spec: &str, monitors: &[Monitor]) -> Option<String> {
    monitors
        .iter()
        .filter(|m| m.matches(spec))
        .min_by_key(|m| m.x)
        .map(|m| m.name.clone())
}

fn area(m: &Monitor) -> std::cmp::Reverse<i64> {
    std::cmp::Reverse(i64::from(m.width) * i64::from(m.height))
}

/// A spec against roles resolved so far, else the monitors themselves.
fn pick(spec: &str, roles: &Roles, monitors: &[Monitor]) -> Option<String> {
    match roles.slot(spec) {
        Some(slot) => slot.map(String::from),
        None => find(spec, monitors),
    }
}

/// Resolve all roles. `main` falls back to the largest monitor; the
/// positional ones follow from it; `comms` and `media` may name a role.
pub fn roles(cfg: &Config, monitors: &[Monitor]) -> Roles {
    let main = match &cfg.main {
        Some(spec) => find(spec, monitors),
        None => monitors
            .iter()
            .min_by_key(|m| (area(m), m.x))
            .map(|m| m.name.clone()),
    };
    let main_x = monitors
        .iter()
        .find(|m| Some(&m.name) == main.as_ref())
        .map(|m| m.x);
    let name = |m: &Monitor| m.name.clone();
    let mut roles = Roles {
        secondary: monitors
            .iter()
            .filter(|m| Some(&m.name) != main.as_ref())
            .min_by_key(|m| (area(m), m.x))
            .map(name),
        left_of_main: main_x.and_then(|mx| {
            monitors
                .iter()
                .filter(|m| m.x < mx)
                .max_by_key(|m| m.x)
                .map(name)
        }),
        right_of_main: main_x.and_then(|mx| {
            monitors
                .iter()
                .filter(|m| m.x > mx)
                .min_by_key(|m| m.x)
                .map(name)
        }),
        leftmost: monitors.iter().min_by_key(|m| m.x).map(name),
        rightmost: monitors.iter().max_by_key(|m| m.x).map(name),
        main,
        ..Roles::default()
    };
    roles.comms = cfg.comms.as_deref().and_then(|s| pick(s, &roles, monitors));
    roles.media = cfg.media.as_deref().and_then(|s| pick(s, &roles, monitors));
    roles
}

/// The widgets' remembered monitors (widget -> selector) that are
/// connected, by name.
pub fn widgets(
    chosen: &BTreeMap<String, String>,
    roles: &Roles,
    monitors: &[Monitor],
) -> BTreeMap<String, String> {
    chosen
        .iter()
        .filter_map(|(w, spec)| Some((w.clone(), pick(spec, roles, monitors)?)))
        .collect()
}
#[cfg(test)]
mod tests {
    use super::*;

    fn mon(name: &str, x: i32, w: i32, h: i32, desc: &str) -> Monitor {
        Monitor {
            name: name.into(),
            x,
            width: w,
            height: h,
            active_ws: 1,
            special_ws: None,
            description: desc.into(),
            ..Default::default()
        }
    }

    fn layout() -> Vec<Monitor> {
        vec![
            mon("DP-2", -2560, 2560, 1440, "AOC CQ27G4 0x0002"),
            mon("DP-1", 0, 3440, 1440, "AOC U34G2G4R3 0x0001"),
            mon("DP-3", 3440, 2560, 1440, "AOC CQ27G4 0x0003"),
        ]
    }

    fn s(v: &str) -> Option<String> {
        Some(v.into())
    }

    #[test]
    fn name_exact() {
        assert_eq!(find("DP-3", &layout()), s("DP-3"));
        assert_eq!(find("DP", &layout()), None);
    }

    #[test]
    fn desc_prefix() {
        assert_eq!(find("desc:AOC U34", &layout()), s("DP-1"));
    }

    #[test]
    fn desc_ambiguous_smallest_x() {
        assert_eq!(find("desc:AOC CQ27G4", &layout()), s("DP-2"));
    }

    #[test]
    fn desc_full_disambiguates() {
        assert_eq!(find("desc:AOC CQ27G4 0x0003", &layout()), s("DP-3"));
    }

    #[test]
    fn main_default_largest() {
        assert_eq!(roles(&Config::default(), &layout()).main, s("DP-1"));
    }

    #[test]
    fn main_tie_smallest_x() {
        let ms = vec![mon("B", 10, 100, 100, ""), mon("A", 5, 100, 100, "")];
        assert_eq!(roles(&Config::default(), &ms).main, s("A"));
    }

    #[test]
    fn missing_monitor_null() {
        let cfg = Config {
            comms: s("HDMI-9"),
            ..Config::default()
        };
        assert_eq!(roles(&cfg, &layout()).comms, None);
    }

    #[test]
    fn empty_monitors_all_null() {
        let cfg = Config {
            main: s("DP-1"),
            comms: s("DP-2"),
            media: s("DP-3"),
            ..Config::default()
        };
        assert_eq!(roles(&cfg, &[]), Roles::default());
    }

    #[test]
    fn cable_swap_follows() {
        let cfg = Config {
            comms: s("desc:AOC CQ27G4 0x0003"),
            ..Config::default()
        };
        let swapped = vec![
            mon("DP-2", 3440, 2560, 1440, "AOC CQ27G4 0x0003"),
            mon("DP-1", 0, 3440, 1440, "AOC U34G2G4R3 0x0001"),
            mon("DP-3", -2560, 2560, 1440, "AOC CQ27G4 0x0002"),
        ];
        assert_eq!(roles(&cfg, &swapped).comms, s("DP-2"));
    }

    #[test]
    fn configured_main_missing_is_null() {
        let cfg = Config {
            main: s("HDMI-9"),
            ..Config::default()
        };
        assert_eq!(roles(&cfg, &layout()).main, None);
    }

    #[test]
    fn positional_roles() {
        let r = roles(&Config::default(), &layout());
        assert_eq!(r.main, s("DP-1"));
        assert_eq!(r.left_of_main, s("DP-2"));
        assert_eq!(r.right_of_main, s("DP-3"));
        assert_eq!(r.leftmost, s("DP-2"));
        assert_eq!(r.rightmost, s("DP-3"));
        // Equal sizes: the leftmost of the others.
        assert_eq!(r.secondary, s("DP-2"));
        assert_eq!(r.slot("primary"), Some(Some("DP-1")));
        let one = &layout()[1..2];
        let r = roles(&Config::default(), one);
        assert_eq!(
            (r.secondary, r.left_of_main, r.right_of_main),
            (None, None, None)
        );
    }

    #[test]
    fn media_by_role_and_by_model() {
        let cfg = Config {
            media: s("right-of-main"),
            comms: s("serial:0x0002"),
            ..Config::default()
        };
        let mut ms = layout();
        for m in &mut ms {
            let parts: Vec<&str> = m.description.split(' ').collect();
            m.make = parts[0].into();
            m.model = parts[1].into();
            m.serial = parts[2].into();
        }
        let r = roles(&cfg, &ms);
        assert_eq!(r.media, s("DP-3"));
        assert_eq!(r.comms, s("DP-2"));
        assert_eq!(find("model:U34G2G4R3", &ms), s("DP-1"));
    }

    #[test]
    fn widgets_resolve_connected_only() {
        let r = roles(&Config::default(), &layout());
        let mut chosen = BTreeMap::new();
        chosen.insert("media".to_string(), "desc:AOC CQ27G4 0x0003".to_string());
        chosen.insert("weather".to_string(), "HDMI-9".to_string());
        chosen.insert("calendar".to_string(), "left-of-main".to_string());
        let w = widgets(&chosen, &r, &layout());
        assert_eq!(w.get("media"), s("DP-3").as_ref());
        assert_eq!(w.get("calendar"), s("DP-2").as_ref());
        assert!(!w.contains_key("weather"));
    }
}

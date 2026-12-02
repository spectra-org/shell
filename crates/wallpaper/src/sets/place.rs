//! Where a set's pictures go: by their monitor keys, then the rest left to
//! right; and which key "Save current" gives each monitor.

use std::collections::BTreeMap;

use spectra_core::model::{Monitor, Roles, SetPicture, stable_selector};

/// The position roles a set is saved with, left to right.
pub const POSITIONS_LEFT_TO_RIGHT: [&str; 5] = [
    "leftmost",
    "left-of-main",
    "main",
    "right-of-main",
    "rightmost",
];

/// The order a monitor's key is looked for: the roles nearest main first,
/// so a three-monitor desk saves left-of-main, main, right-of-main.
const SAVE_ORDER: [&str; 5] = [
    "main",
    "left-of-main",
    "right-of-main",
    "leftmost",
    "rightmost",
];

/// Connector -> picture for the connected `monitors`: (1) each picture on
/// the monitor its key selects; (2) monitors left over take the unused
/// pictures left to right; (3) any still left keep their own (absent);
/// pictures left over are skipped.
pub fn place(pics: &[SetPicture], monitors: &[Monitor], roles: &Roles) -> BTreeMap<String, String> {
    let mut out = BTreeMap::new();
    let mut used = vec![false; pics.len()];
    for (i, p) in pics.iter().enumerate() {
        if let Some(m) = monitors
            .iter()
            .find(|m| !out.contains_key(&m.name) && roles.selects(&p.monitor, m))
        {
            out.insert(m.name.clone(), p.path.clone());
            used[i] = true;
        }
    }
    let mut rest: Vec<&Monitor> = monitors
        .iter()
        .filter(|m| !out.contains_key(&m.name))
        .collect();
    rest.sort_by_key(|m| (m.x, m.name.clone()));
    let mut unused = pics.iter().zip(&used).filter(|(_, u)| !**u).map(|(p, _)| p);
    for m in rest {
        let Some(p) = unused.next() else { break };
        out.insert(m.name.clone(), p.path.clone());
    }
    out
}

/// The key "Save current" gives `m`: its position role, else its stable id.
pub fn key_for(m: &Monitor, monitors: &[Monitor], roles: &Roles) -> String {
    SAVE_ORDER
        .iter()
        .find(|r| roles.slot(r) == Some(Some(m.name.as_str())))
        .map(|r| (*r).to_string())
        .unwrap_or_else(|| stable_selector(m, monitors))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn mon(name: &str, x: i32, model: &str) -> Monitor {
        Monitor {
            name: name.into(),
            x,
            width: 2560,
            height: 1440,
            model: model.into(),
            ..Default::default()
        }
    }
    /// Your desk: two identical side monitors around an ultrawide main.
    fn desk() -> (Vec<Monitor>, Roles) {
        let ms = vec![
            mon("DP-1", 0, "U34"),
            mon("DP-2", -2560, "CQ27"),
            mon("DP-3", 3440, "CQ27"),
        ];
        let roles = Roles {
            main: Some("DP-1".into()),
            left_of_main: Some("DP-2".into()),
            right_of_main: Some("DP-3".into()),
            leftmost: Some("DP-2".into()),
            rightmost: Some("DP-3".into()),
            ..Default::default()
        };
        (ms, roles)
    }
    fn pic(m: &str, p: &str) -> SetPicture {
        SetPicture {
            monitor: m.into(),
            path: p.into(),
        }
    }
    fn three() -> Vec<SetPicture> {
        vec![
            pic("left-of-main", "/l"),
            pic("main", "/m"),
            pic("right-of-main", "/r"),
        ]
    }
    fn placed(v: &[(&str, &str)]) -> BTreeMap<String, String> {
        v.iter()
            .map(|(a, b)| (a.to_string(), b.to_string()))
            .collect()
    }

    #[test]
    fn by_position() {
        let (ms, roles) = desk();
        assert_eq!(
            place(&three(), &ms, &roles),
            placed(&[("DP-1", "/m"), ("DP-2", "/l"), ("DP-3", "/r")])
        );
    }

    #[test]
    fn fewer_monitors_skip_the_missing_picture() {
        // Right monitor unplugged: left and main as saved.
        let ms = vec![mon("DP-1", 0, "U34"), mon("DP-2", -2560, "CQ27")];
        let roles = Roles {
            main: Some("DP-1".into()),
            left_of_main: Some("DP-2".into()),
            ..Default::default()
        };
        assert_eq!(
            place(&three(), &ms, &roles),
            placed(&[("DP-1", "/m"), ("DP-2", "/l")])
        );
    }

    #[test]
    fn unmatched_monitors_take_the_rest_left_to_right() {
        // A laptop (main) and one screen right of it, matched by nothing
        // but main: the screen takes the first unused picture.
        let ms = vec![mon("eDP-1", 0, "lap"), mon("HDMI-A-1", 1920, "tv")];
        let roles = Roles {
            main: Some("eDP-1".into()),
            ..Default::default()
        };
        assert_eq!(
            place(&three(), &ms, &roles),
            placed(&[("HDMI-A-1", "/l"), ("eDP-1", "/m")])
        );
    }

    #[test]
    fn extra_monitors_keep_their_own() {
        let (ms, roles) = desk();
        let two = vec![pic("main", "/m"), pic("right-of-main", "/r")];
        assert_eq!(
            place(&two, &ms, &roles),
            placed(&[("DP-1", "/m"), ("DP-3", "/r")])
        );
        assert!(place(&two, &[], &roles).is_empty());
    }

    #[test]
    fn save_keys_positions_then_stable_ids() {
        let (ms, roles) = desk();
        let keys: Vec<String> = ms.iter().map(|m| key_for(m, &ms, &roles)).collect();
        assert_eq!(keys, ["main", "left-of-main", "right-of-main"]);
        // No roles known: the stable id (here the connector: same model, no serial).
        let k = key_for(&ms[2], &ms, &Roles::default());
        assert_eq!(k, "DP-3");
    }
}

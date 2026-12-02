//! Per-monitor bar resolution.

use spectra_core::model::{BarInfo, Monitor, Roles};

use crate::{Config, Override};

fn applies(o: &Override, m: &Monitor, roles: &Roles) -> bool {
    match roles.slot(&o.matcher) {
        Some(slot) => slot == Some(m.name.as_str()),
        None => m.matches(&o.matcher),
    }
}
pub fn bar_info(cfg: &Config, monitors: &[Monitor], roles: &Roles) -> BarInfo {
    let base = cfg.base();
    let map = monitors
        .iter()
        .map(|m| {
            let bar = match cfg.monitors.iter().find(|o| applies(o, m, roles)) {
                Some(o) => o.apply(&base),
                None => base.clone(),
            };
            (m.name.clone(), bar)
        })
        .collect();
    BarInfo {
        default: base,
        monitors: map,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use spectra_core::model::{Bar, BarWorkspaces};

    fn mon(name: &str, desc: &str) -> Monitor {
        Monitor {
            name: name.into(),
            x: 0,
            width: 1,
            height: 1,
            active_ws: 1,
            special_ws: None,
            description: desc.into(),
            ..Default::default()
        }
    }

    fn cfg(t: &str) -> Config {
        toml::from_str(t).unwrap()
    }

    fn roles(main: &str, comms: &str) -> Roles {
        Roles {
            main: Some(main.into()),
            comms: Some(comms.into()),
            media: None,
            ..Default::default()
        }
    }

    #[test]
    fn role_override_follows_role() {
        let c = cfg("[[monitors]]\nmatch = \"comms\"\nentries = [\"clock\"]");
        let ms = [mon("DP-1", "a"), mon("DP-2", "b")];
        let i = bar_info(&c, &ms, &roles("DP-1", "DP-2"));
        assert_eq!(i.monitors["DP-2"].entries, vec!["clock"]);
        assert_eq!(i.monitors["DP-1"].entries, Bar::default().entries);
        let i = bar_info(&c, &ms, &roles("DP-2", "DP-1"));
        assert_eq!(i.monitors["DP-1"].entries, vec!["clock"]);
        assert_eq!(i.monitors["DP-2"].entries, Bar::default().entries);
        let none = Roles::default();
        let i = bar_info(&c, &ms, &none);
        assert_eq!(i.monitors["DP-1"].entries, Bar::default().entries);
    }

    #[test]
    fn desc_and_port_match() {
        let c = cfg("[[monitors]]\nmatch = \"desc:AOC\"\nposition = \"right\"\n\
             [[monitors]]\nmatch = \"HDMI-A-1\"\nenable = false");
        let ms = [
            mon("DP-1", "AOC U34"),
            mon("HDMI-A-1", "x"),
            mon("DP-2", "y"),
        ];
        let i = bar_info(&c, &ms, &Roles::default());
        assert_eq!(
            i.monitors["DP-1"].position,
            spectra_core::model::BarPosition::Right
        );
        assert!(!i.monitors["HDMI-A-1"].enable);
        assert_eq!(i.monitors["DP-2"], Bar::default());
    }

    #[test]
    fn corners_default_round_and_override() {
        let c = cfg("corners = \"square\"\n[[monitors]]\nmatch = \"DP-1\"\ncorners = \"round\"");
        assert_eq!(Bar::default().corners, spectra_core::model::BarCorners::All);
        assert_eq!(cfg("").base().corners, spectra_core::model::BarCorners::All);
        assert!(toml::from_str::<crate::Config>("corners = \"all\"").is_ok());
        let i = bar_info(&c, &[mon("DP-1", "a"), mon("DP-2", "b")], &Roles::default());
        assert_eq!(i.default.corners, spectra_core::model::BarCorners::Square);
        assert_eq!(
            i.monitors["DP-1"].corners,
            spectra_core::model::BarCorners::Round
        );
        assert_eq!(
            i.monitors["DP-2"].corners,
            spectra_core::model::BarCorners::Square
        );
    }

    #[test]
    fn corners_unknown_is_error() {
        assert!(toml::from_str::<crate::Config>("corners = \"pointy\"").is_err());
    }

    #[test]
    fn first_override_wins() {
        let c = cfg("[[monitors]]\nmatch = \"DP-1\"\nentries = [\"clock\"]\n\
             [[monitors]]\nmatch = \"desc:A\"\nentries = [\"audio\"]");
        let i = bar_info(&c, &[mon("DP-1", "AOC")], &Roles::default());
        assert_eq!(i.monitors["DP-1"].entries, vec!["clock"]);
    }

    #[test]
    fn unplugged_monitor_dropped() {
        let c = cfg("");
        let i = bar_info(&c, &[mon("DP-1", "a")], &Roles::default());
        assert!(!i.monitors.contains_key("DP-3"));
        assert!(i.monitors.contains_key("DP-1"));
    }

    #[test]
    fn override_subtable_replaces_whole() {
        let c = cfg("workspaces = { per_monitor = 0 }\n\
             [[monitors]]\nmatch = \"DP-1\"\nworkspaces = { shown = 3 }");
        assert_eq!(c.base().workspaces.per_monitor, 0);
        let i = bar_info(&c, &[mon("DP-1", "a")], &Roles::default());
        assert_eq!(
            i.monitors["DP-1"].workspaces,
            BarWorkspaces {
                shown: 3,
                ..BarWorkspaces::default()
            }
        );
    }
}

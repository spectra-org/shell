use spectra_core::model::{Monitor, Roles};

/// The monitor for the stats panel: never the main monitor, never the
/// game's. Then the `override_` selector, the `comms` monitor, the nearest
/// monitor right of the game's (largest without a game), else left. `None`
/// when no other monitor is left.
pub fn pick_monitor(
    monitors: &[Monitor],
    roles: &Roles,
    game_monitor: Option<&str>,
    override_: Option<&str>,
) -> Option<String> {
    let others: Vec<&Monitor> = monitors
        .iter()
        .filter(|m| {
            roles.main.as_deref() != Some(m.name.as_str()) && Some(m.name.as_str()) != game_monitor
        })
        .collect();
    if let Some(o) = override_
        && let Some(m) = others.iter().find(|m| roles.selects(o, m))
    {
        return Some(m.name.clone());
    }
    if let Some(m) = others
        .iter()
        .find(|m| roles.comms.as_deref() == Some(m.name.as_str()))
    {
        return Some(m.name.clone());
    }
    let anchor = game_monitor
        .and_then(|g| monitors.iter().find(|m| m.name == g))
        .or_else(|| {
            monitors
                .iter()
                .max_by_key(|m| i64::from(m.width) * i64::from(m.height))
        })?;
    let right = others.iter().filter(|m| m.x > anchor.x).min_by_key(|m| m.x);
    let left = others.iter().filter(|m| m.x < anchor.x).max_by_key(|m| m.x);
    right.or(left).map(|m| m.name.clone())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn mon(name: &str, x: i32, width: i32) -> Monitor {
        Monitor {
            name: name.into(),
            x,
            width,
            height: 1440,
            active_ws: 1,
            special_ws: None,
            description: String::new(),
            ..Default::default()
        }
    }

    fn layout() -> Vec<Monitor> {
        vec![
            mon("DP-2", -2560, 2560),
            mon("DP-1", 0, 3440),
            mon("DP-3", 3440, 2560),
        ]
    }

    fn roles(main: Option<&str>, comms: Option<&str>) -> Roles {
        Roles {
            main: main.map(Into::into),
            comms: comms.map(Into::into),
            ..Default::default()
        }
    }

    fn pick(r: &Roles, game: Option<&str>, o: Option<&str>) -> Option<String> {
        pick_monitor(&layout(), r, game, o)
    }

    #[test]
    fn right_of_game() {
        assert_eq!(
            pick(&Roles::default(), Some("DP-1"), None).as_deref(),
            Some("DP-3")
        );
    }

    #[test]
    fn rightmost_falls_back_left() {
        assert_eq!(
            pick(&Roles::default(), Some("DP-3"), None).as_deref(),
            Some("DP-1")
        );
    }

    #[test]
    fn no_game_anchors_largest() {
        assert_eq!(pick(&Roles::default(), None, None).as_deref(), Some("DP-3"));
    }

    #[test]
    fn override_used() {
        assert_eq!(
            pick(&Roles::default(), Some("DP-1"), Some("DP-2")).as_deref(),
            Some("DP-2")
        );
    }

    #[test]
    fn override_missing_ignored() {
        assert_eq!(
            pick(&Roles::default(), Some("DP-1"), Some("HDMI-9")).as_deref(),
            Some("DP-3")
        );
    }

    #[test]
    fn override_equals_game_ignored() {
        assert_eq!(
            pick(&Roles::default(), Some("DP-1"), Some("DP-1")).as_deref(),
            Some("DP-3")
        );
    }

    #[test]
    fn single_monitor_none() {
        assert_eq!(
            pick_monitor(
                &[mon("DP-1", 0, 3440)],
                &Roles::default(),
                Some("DP-1"),
                None
            ),
            None
        );
    }

    #[test]
    fn never_main_override() {
        let r = roles(Some("DP-2"), None);
        for o in ["DP-2", "main"] {
            assert_eq!(
                pick(&r, Some("DP-1"), Some(o)).as_deref(),
                Some("DP-3"),
                "{o}"
            );
        }
    }

    #[test]
    fn never_main_nearest() {
        let r = roles(Some("DP-3"), None);
        assert_eq!(pick(&r, Some("DP-1"), None).as_deref(), Some("DP-2"));
    }

    #[test]
    fn never_game_monitor_override() {
        let r = roles(Some("DP-2"), None);
        assert_eq!(
            pick(&r, Some("DP-3"), Some("DP-3")).as_deref(),
            Some("DP-1")
        );
    }

    #[test]
    fn override_selector_role_desc_connector() {
        let mut m = layout();
        m[0].description = "Dell U2723QE ABC".into();
        let r = Roles {
            leftmost: Some("DP-2".into()),
            ..roles(Some("DP-1"), None)
        };
        for spec in ["leftmost", "desc:Dell U2723QE", "DP-2"] {
            assert_eq!(
                pick_monitor(&m, &r, Some("DP-3"), Some(spec)).as_deref(),
                Some("DP-2"),
                "{spec}"
            );
        }
    }

    #[test]
    fn comms_beats_nearest() {
        let r = roles(Some("DP-1"), Some("DP-2"));
        assert_eq!(pick(&r, Some("DP-1"), None).as_deref(), Some("DP-2"));
    }

    #[test]
    fn override_beats_comms() {
        let r = roles(Some("DP-1"), Some("DP-2"));
        assert_eq!(pick(&r, None, Some("DP-3")).as_deref(), Some("DP-3"));
    }

    #[test]
    fn comms_that_is_main_or_game_is_skipped() {
        let r = roles(Some("DP-1"), Some("DP-1"));
        assert_eq!(pick(&r, Some("DP-2"), None).as_deref(), Some("DP-3"));
    }

    #[test]
    fn nothing_left_shows_nothing() {
        let two = [mon("DP-1", 0, 3440), mon("DP-2", 3440, 2560)];
        let r = roles(Some("DP-1"), None);
        assert_eq!(pick_monitor(&two, &r, Some("DP-2"), None), None);
        assert_eq!(
            pick_monitor(&two, &r, Some("DP-1"), None).as_deref(),
            Some("DP-2")
        );
    }
}

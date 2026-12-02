use serde::{Deserialize, Serialize};

/// Widget corner on a monitor (media, weather).
#[derive(Deserialize, Serialize, Debug, Clone, Copy, PartialEq, Eq, schemars::JsonSchema)]
#[serde(rename_all = "kebab-case")]
pub enum Position {
    TopLeft,
    TopRight,
    BottomLeft,
    BottomRight,
    Center,
}

impl Position {
    pub fn as_str(self) -> &'static str {
        match self {
            Position::TopLeft => "top-left",
            Position::TopRight => "top-right",
            Position::BottomLeft => "bottom-left",
            Position::BottomRight => "bottom-right",
            Position::Center => "center",
        }
    }
}

/// Whether a desktop widget moves away when its spot is covered.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Follow {
    /// A window overlaps the widget's area on that monitor's workspace.
    #[default]
    Covered,
    /// Any window on that monitor's workspace.
    Busy,
    /// It stays put.
    Off,
}

impl Follow {
    pub fn as_str(self) -> &'static str {
        match self {
            Follow::Covered => "covered",
            Follow::Busy => "busy",
            Follow::Off => "off",
        }
    }
}

/// Where a desktop widget sits: on the desktop or docked to a
/// screen edge, part of the frame.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Place {
    #[default]
    Float,
    Dock,
}

impl Place {
    pub fn as_str(self) -> &'static str {
        match self {
            Place::Float => "float",
            Place::Dock => "dock",
        }
    }
}

/// A docked widget's shape: full height along the edge or only
/// as tall as its content, joined to the screen top or bottom.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum DockLook {
    #[default]
    Panel,
    Card,
}

impl DockLook {
    pub fn as_str(self) -> &'static str {
        match self {
            DockLook::Panel => "panel",
            DockLook::Card => "card",
        }
    }
}

/// Checks `place` against `position`: a dock's edge comes from a
/// corner, so `center` can't dock. The caller adds its section name.
pub fn check_place(place: Place, position: Position) -> Result<(), String> {
    if place == Place::Dock && position == Position::Center {
        return Err("widget.place = \"dock\" needs a corner position, not \"center\"".into());
    }
    Ok(())
}

/// Checks a widget's `follow_monitors`: each entry a role, a port or a
/// `desc:` spec, like `monitor`. The caller adds its section name.
pub fn check_follow_monitors(specs: &[String]) -> Result<(), String> {
    match specs.iter().find(|m| m.is_empty() || m.as_str() == "desc:") {
        Some(m) => Err(format!(
            "widget.follow_monitors: {m:?} must be a role, a port or a desc: spec"
        )),
        None => Ok(()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn follow_parses() {
        #[derive(Deserialize)]
        struct W {
            #[serde(default)]
            follow: Follow,
        }
        let f = |t: &str| toml::from_str::<W>(t).map(|w| w.follow);
        assert_eq!(f("").unwrap(), Follow::Covered);
        assert_eq!(f("follow = \"busy\"").unwrap(), Follow::Busy);
        assert_eq!(f("follow = \"off\"").unwrap(), Follow::Off);
        assert!(f("follow = \"always\"").is_err());
        assert_eq!(Follow::Covered.as_str(), "covered");
        assert_eq!(Follow::Busy.as_str(), "busy");
        assert_eq!(Follow::Off.as_str(), "off");
    }

    #[test]
    fn place_and_dock_parse() {
        #[derive(Deserialize)]
        struct W {
            #[serde(default)]
            place: Place,
            #[serde(default)]
            dock: DockLook,
        }
        let w = |t: &str| toml::from_str::<W>(t).map(|w| (w.place, w.dock));
        assert_eq!(w("").unwrap(), (Place::Float, DockLook::Panel));
        assert_eq!(
            w("place = \"dock\"\ndock = \"card\"").unwrap(),
            (Place::Dock, DockLook::Card)
        );
        assert!(w("place = \"bar\"").is_err());
        assert!(w("dock = \"bar\"").is_err());
        assert_eq!(Place::Float.as_str(), "float");
        assert_eq!(Place::Dock.as_str(), "dock");
        assert_eq!(DockLook::Panel.as_str(), "panel");
        assert_eq!(DockLook::Card.as_str(), "card");
    }

    #[test]
    fn dock_needs_a_corner() {
        assert!(check_place(Place::Dock, Position::TopRight).is_ok());
        assert!(check_place(Place::Dock, Position::BottomLeft).is_ok());
        assert!(check_place(Place::Float, Position::Center).is_ok());
        assert!(
            check_place(Place::Dock, Position::Center)
                .unwrap_err()
                .starts_with("widget.place")
        );
    }

    #[test]
    fn follow_monitors_check() {
        let c = |v: &[&str]| {
            let v: Vec<String> = v.iter().map(|s| s.to_string()).collect();
            check_follow_monitors(&v)
        };
        assert!(c(&[]).is_ok());
        assert!(c(&["main", "DP-3", "desc:LG"]).is_ok());
        assert!(c(&[""]).unwrap_err().starts_with("widget.follow_monitors"));
        assert!(
            c(&["desc:"])
                .unwrap_err()
                .starts_with("widget.follow_monitors")
        );
    }
}

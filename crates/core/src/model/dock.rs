use serde::{Deserialize, Serialize};

/// What a dock on game mode's edge does while game mode is on: slide
/// out for the stats panel, or stay beside it.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum GamingDock {
    #[default]
    Replace,
    Stack,
}

impl GamingDock {
    pub fn as_str(self) -> &'static str {
        match self {
            GamingDock::Replace => "replace",
            GamingDock::Stack => "stack",
        }
    }
}

/// How the sections of one dock are set apart: even padding and gaps on
/// the dock's surface (default), a full-width line in each gap, or a
/// lighter card per section.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum DockSeparate {
    #[default]
    Spaced,
    Hairline,
    Cards,
}

/// Dock-wide settings, `[dock]`.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct DockInfo {
    pub separate: DockSeparate,
}

crate::part!(DockInfo = "dock");

#[cfg(test)]
mod tests {
    use super::*;
    use crate::game::GamingInfo;

    #[test]
    fn gaming_dock_parses() {
        #[derive(Deserialize)]
        struct G {
            #[serde(default)]
            dock: GamingDock,
        }
        let g = |t: &str| toml::from_str::<G>(t).map(|g| g.dock);
        assert_eq!(g("").unwrap(), GamingDock::Replace);
        assert_eq!(g("dock = \"stack\"").unwrap(), GamingDock::Stack);
        assert!(g("dock = \"hide\"").is_err());
        assert_eq!(GamingInfo::default().dock, "replace");
        assert_eq!(GamingDock::Stack.as_str(), "stack");
    }
}

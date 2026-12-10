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

/// Which docks retract (hidden, reserving nothing, until `spectra:dock`
/// opens them): one on the main monitor (default), every one, or none.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum DockRetract {
    #[default]
    Main,
    Always,
    Never,
}

/// How an opened retracting dock meets the windows: it reserves its
/// column again so they make room (default), or slides over them.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum DockOpen {
    #[default]
    Reserve,
    Overlay,
}

/// Dock-wide settings, `[dock]`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct DockInfo {
    pub separate: DockSeparate,
    pub retract: DockRetract,
    pub stay_open: bool,
    pub open: DockOpen,
}

impl Default for DockInfo {
    fn default() -> Self {
        DockInfo {
            separate: DockSeparate::default(),
            retract: DockRetract::default(),
            stay_open: true,
            open: DockOpen::default(),
        }
    }
}

crate::part!(DockInfo = "dock");

#[cfg(test)]
mod tests {
    use super::*;
    use crate::game::GamingInfo;

    #[test]
    fn dock_info_defaults_and_old_peers() {
        let d = DockInfo::default();
        assert_eq!(d.retract, DockRetract::Main);
        assert!(d.stay_open);
        assert_eq!(d.open, DockOpen::Reserve);
        let j = serde_json::to_value(d).unwrap();
        assert_eq!(j["retract"], "main");
        assert_eq!(j["stay_open"], true);
        assert_eq!(j["open"], "reserve");
        // A peer that only knows `separate` still reads.
        let old: DockInfo = serde_json::from_str(r#"{"separate":"cards"}"#).unwrap();
        assert_eq!(old.separate, DockSeparate::Cards);
        assert!(old.stay_open);
    }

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

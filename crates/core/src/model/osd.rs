use serde::{Deserialize, Serialize};

/// How the OSD draws its values: rings on one drawer joined to the
/// screen edge (default), rings on their own discs, rings on one card,
/// bare rings, sliders on a card.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum OsdLook {
    #[default]
    Drawer,
    Discs,
    Card,
    Bare,
    Sliders,
}

/// The OSD's direction: `auto` follows its spot (a column on a left or
/// right edge, a row on the top or bottom).
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum OsdOrientation {
    #[default]
    Auto,
    Vertical,
    Horizontal,
}

/// OSD configuration.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct OsdInfo {
    pub enable: bool,
    pub entries: Vec<String>,
    pub hide_delay_ms: u64,
    pub monitor: String,
    pub monitors: Vec<String>,
    pub hidden: bool,
    #[serde(default)]
    pub look: OsdLook,
    #[serde(default)]
    pub orientation: OsdOrientation,
    /// Show on hovering the screen edge where the OSD sits.
    #[serde(default = "default_hover")]
    pub hover: bool,
}

fn default_hover() -> bool {
    true
}

impl Default for OsdInfo {
    fn default() -> Self {
        OsdInfo {
            enable: true,
            entries: vec!["volume".into(), "brightness".into(), "keyboard".into()],
            hide_delay_ms: 2000,
            monitor: "focused".into(),
            monitors: Vec::new(),
            hidden: false,
            look: OsdLook::default(),
            orientation: OsdOrientation::default(),
            hover: true,
        }
    }
}

crate::part!(OsdInfo = "osd");

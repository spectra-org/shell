use serde::{Deserialize, Serialize};

/// Compatibility switches.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct CompatInfo {
    /// The shell answers Caelestia's Hyprland globals too.
    pub caelestia_shortcuts: bool,
}

crate::part!(CompatInfo = "compat");

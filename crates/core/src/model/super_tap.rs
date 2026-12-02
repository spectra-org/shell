use serde::{Deserialize, Serialize};

/// When a bare SUPER tap toggles the launcher.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "snake_case")]
pub enum SuperTapWhen {
    Off,
    Always,
    /// Not while the focused monitor shows a fullscreen window.
    #[default]
    NotFullscreen,
}

/// `[launcher.super_tap]`: SUPER pressed and released alone toggles the
/// launcher. Needs the SUPER_L binds (`programs.spectra.hyprland.superTap`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct SuperTap {
    /// When a tap toggles the launcher.
    pub when: SuperTapWhen,
    /// The longest hold that still counts as a tap, 50-2000 ms.
    #[schemars(range(min = 50, max = 2000))]
    pub hold_ms: u32,
}

impl Default for SuperTap {
    fn default() -> Self {
        Self {
            when: SuperTapWhen::default(),
            hold_ms: 400,
        }
    }
}

/// What the shell saw of a SUPER tap: SUPER pressed, SUPER released with
/// nothing else in between, or something else pressed while it was held.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum TapEvent {
    Down,
    Up,
    Interrupt,
}

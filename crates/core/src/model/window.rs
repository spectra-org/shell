use serde::{Deserialize, Serialize};

/// The title bar and buttons of the shell's own windows (home, settings,
/// welcome, plugin windows).
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "snake_case")]
pub enum Decorations {
    /// The window's own minimize, maximize and close in its header on a
    /// floating desktop (KDE, GNOME) and nothing on a tiling one
    /// (Hyprland, sway, niri, river).
    #[default]
    Auto,
    /// Always the window's own buttons (no desktop title bar).
    App,
    /// The desktop's title bar.
    System,
    /// Neither (the header still moves the window, the edges resize).
    None,
}

/// `[window]` as the QML needs it.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct WindowInfo {
    pub decorations: Decorations,
}

crate::part!(WindowInfo = "window");

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn auto_by_default_and_snake_case() {
        let v = serde_json::to_value(WindowInfo::default()).unwrap();
        assert_eq!(v, serde_json::json!({"decorations": "auto"}));
    }
}

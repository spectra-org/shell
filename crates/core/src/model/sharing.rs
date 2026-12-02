use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum CastKind {
    Monitor,
    Window,
    Region,
    /// A workspace share (Hyprland 0.57: `screencastv2>>1,workspace,<name>`).
    Workspace,
    /// Unknown kind from the compositor; the kind string is never forwarded.
    Other,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
/// Active screen shares.
pub struct Sharing {
    /// Shared monitor names, sorted (whole monitors and regions).
    pub monitors: Vec<String>,
    /// A window share is active.
    pub window: bool,
    /// Monitor for the indicator; `None` means every monitor.
    pub indicator: Option<String>,
    /// What exactly is shared, for the frame and the card:
    /// monitors shared whole, monitors with a region share (the region's box
    /// is not known), workspace names, and the addresses (`0x…`) of shared
    /// windows when Hyprland's title matched exactly one window (titles never
    /// leave `crates/hyprland`, 009). All sorted.
    #[serde(default)]
    pub full: Vec<String>,
    #[serde(default)]
    pub regions: Vec<String>,
    #[serde(default)]
    pub workspaces: Vec<String>,
    #[serde(default)]
    pub windows: Vec<String>,
    /// How Hyprland draws each shared window, by address: the
    /// frame goes round its border with matching corners.
    #[serde(default)]
    pub window_looks: std::collections::BTreeMap<String, WindowLook>,
}

/// A window's corners and border as Hyprland draws them right now (its rules
/// applied): `decoration:rounding`, `decoration:rounding_power`,
/// `general:border_size` (`hyprctl getprop`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct WindowLook {
    pub rounding: f64,
    pub power: f64,
    pub border: f64,
}

/// Which monitors a screen share exposes; `held` while the privacy hold lasts.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Exposure {
    pub held: bool,
    pub all: bool,
    pub monitors: Vec<String>,
}

/// How the shell shows a running share, `[sharing.indicator] look`:
/// a red chip in the bar (default), a tab from the top edge, the bar
/// turns red, or nothing beyond the plain modes glyph.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum ShareIndicatorLook {
    #[default]
    Chip,
    Tab,
    Bar,
    None,
}

/// A named set of monitors for the share indicator.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum ShareScope {
    /// Every monitor (default).
    #[default]
    All,
    /// The shared monitors; every monitor when none is known (a window share).
    Shared,
    /// The comms monitor (`[monitors] comms`); every monitor without one.
    Comms,
}

/// `[sharing.indicator] monitors`: a scope, or a list of monitors, each a
/// role (`comms`, `leftmost`, ...), `desc:`, `make:`, `model:`, `serial:` or a
/// connector name; the daemon resolves them to connected monitor names.
#[derive(Deserialize, Serialize, Debug, Clone, PartialEq, Eq, schemars::JsonSchema)]
#[serde(untagged)]
pub enum ShareMonitors {
    Scope(ShareScope),
    List(Vec<String>),
}

impl Default for ShareMonitors {
    fn default() -> Self {
        Self::Scope(ShareScope::All)
    }
}

/// `[sharing.indicator] frame_monitors`: where the frame goes.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum ShareFrameMonitors {
    #[default]
    Shared,
    All,
}

/// The share indicator's settings, `[sharing.indicator]`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct ShareIndicator {
    pub look: ShareIndicatorLook,
    pub monitors: ShareMonitors,
    /// A thin red line round what is shared.
    pub frame: bool,
    pub frame_monitors: ShareFrameMonitors,
    /// How a shared workspace is marked in its monitor's bar.
    pub workspace_mark: ShareWorkspaceMark,
}

/// `[sharing.indicator] workspace_mark`: a red outline round the whole
/// slot (default), the slot tinted, a ring on the slot's dot, or nothing.
#[derive(
    Deserialize, Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum ShareWorkspaceMark {
    #[default]
    Encase,
    Tint,
    Dot,
    None,
}

impl Default for ShareIndicator {
    fn default() -> Self {
        Self {
            look: Default::default(),
            monitors: Default::default(),
            frame: true,
            frame_monitors: Default::default(),
            workspace_mark: ShareWorkspaceMark::Encase,
        }
    }
}

impl ShareIndicator {
    pub fn validate(&self) -> Result<(), String> {
        if let ShareMonitors::List(l) = &self.monitors {
            if l.is_empty() {
                return Err(
                    "sharing.indicator: monitors = [] shows it nowhere; use look = \"none\"".into(),
                );
            }
            if l.iter().any(|m| m.trim().is_empty()) {
                return Err("sharing.indicator: an empty monitor name in monitors".into());
            }
        }
        Ok(())
    }
}

impl ShareIndicator {
    /// The same settings with a monitor list resolved to connected monitor
    /// names (the shell compares names): each entry may be a role,
    /// `desc:`/`make:`/`model:`/`serial:` or a connector. Entries matching no
    /// connected monitor drop out; an empty list shows everywhere (the shell's
    /// fallback).
    pub fn resolved(&self, monitors: &[super::Monitor], roles: &super::Roles) -> Self {
        let mut out = self.clone();
        if let ShareMonitors::List(l) = &self.monitors {
            out.monitors = ShareMonitors::List(roles.select_ordered(l, monitors));
        }
        out
    }
}

crate::part!(ShareIndicator = "sharing_indicator");

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{Monitor, Roles};

    fn mon(name: &str, description: &str) -> Monitor {
        Monitor {
            name: name.into(),
            description: description.into(),
            ..Default::default()
        }
    }

    fn list(specs: &[&str]) -> ShareIndicator {
        ShareIndicator {
            monitors: ShareMonitors::List(specs.iter().map(|s| s.to_string()).collect()),
            ..Default::default()
        }
    }

    #[test]
    fn list_entries_resolve_to_names() {
        let monitors = [mon("DP-1", "Dell X"), mon("DP-2", "AOC Y"), mon("DP-3", "")];
        let roles = Roles {
            comms: Some("DP-3".into()),
            ..Default::default()
        };
        let got = list(&["comms", "desc:AOC", "DP-1", "HDMI-9"]).resolved(&monitors, &roles);
        assert_eq!(
            got.monitors,
            ShareMonitors::List(vec!["DP-3".into(), "DP-2".into(), "DP-1".into()])
        );
    }

    #[test]
    fn scopes_pass_through() {
        let i = ShareIndicator {
            monitors: ShareMonitors::Scope(ShareScope::Comms),
            ..Default::default()
        };
        assert_eq!(i.resolved(&[], &Roles::default()), i);
    }
}

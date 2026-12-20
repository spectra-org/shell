use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use super::{Role, Selector};

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
pub struct Monitor {
    pub name: String,
    pub x: i32,
    pub width: i32,
    pub height: i32,
    pub active_ws: i64,
    pub special_ws: Option<i64>,
    pub description: String,
    #[serde(default)]
    pub make: String,
    #[serde(default)]
    pub model: String,
    /// Empty when the monitor reports none.
    #[serde(default)]
    pub serial: String,
}
/// A laptop's built-in panel (`eDP`, `LVDS`, `DSI` connectors).
pub fn is_panel(name: &str) -> bool {
    ["eDP", "LVDS", "DSI"].iter().any(|p| name.starts_with(p))
}

impl Monitor {
    /// Does a non-role spec (`make:`, `model:`, `serial:`, `desc:` or a
    /// connector name) select this monitor? Roles need `Roles::selects`.
    pub fn matches(&self, spec: &str) -> bool {
        Selector::parse(spec).names(self)
    }
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Window {
    /// The compositor's handle (Hyprland: `0x…`); never a title.
    #[serde(default)]
    pub address: String,
    pub class: String,
    pub pid: i32,
    pub content_type: String,
    pub workspace: i64,
    pub monitor: String,
    pub hidden: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Snapshot {
    pub monitors: Vec<Monitor>,
    pub windows: Vec<Window>,
}

/// Resolved monitor roles: monitor names, `None` when unassigned.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
pub struct Roles {
    pub main: Option<String>,
    pub comms: Option<String>,
    pub media: Option<String>,
    #[serde(default)]
    pub secondary: Option<String>,
    #[serde(default)]
    pub left_of_main: Option<String>,
    #[serde(default)]
    pub right_of_main: Option<String>,
    #[serde(default)]
    pub leftmost: Option<String>,
    #[serde(default)]
    pub rightmost: Option<String>,
    /// Widget -> the connected monitor its remembered choice names (120);
    /// absent: the widget's `monitor` key applies.
    #[serde(default)]
    pub widgets: BTreeMap<String, String>,
    /// A right click on a widget opens the "Show on" map (`[monitors]
    /// widget_menu`); off: `widgets` stays empty.
    #[serde(default)]
    pub widget_menu: bool,
}

impl Roles {
    /// `Some(slot)` when `spec` names a role (main/primary, comms, media,
    /// secondary, left-of-main, right-of-main, leftmost, rightmost); the
    /// slot is that role's monitor.
    pub fn slot(&self, spec: &str) -> Option<Option<&str>> {
        let r = match Role::parse(spec)? {
            Role::Main => &self.main,
            Role::Comms => &self.comms,
            Role::Media => &self.media,
            Role::Secondary => &self.secondary,
            Role::LeftOfMain => &self.left_of_main,
            Role::RightOfMain => &self.right_of_main,
            Role::Leftmost => &self.leftmost,
            Role::Rightmost => &self.rightmost,
        };
        Some(r.as_deref())
    }

    /// Does `spec` (role, port or `desc:`) select `m`? A role with an empty
    /// slot selects nothing.
    pub fn selects(&self, spec: &str, m: &Monitor) -> bool {
        match self.slot(spec) {
            Some(slot) => slot == Some(m.name.as_str()),
            None => m.matches(spec),
        }
    }

    /// The connected monitors that `specs` select, in spec order, each once.
    /// A spec matching several takes them in `monitors` order.
    pub fn select_ordered(&self, specs: &[String], monitors: &[Monitor]) -> Vec<String> {
        let mut out: Vec<String> = Vec::new();
        for spec in specs {
            for m in monitors {
                if self.selects(spec, m) && !out.contains(&m.name) {
                    out.push(m.name.clone());
                }
            }
        }
        out
    }
}

/// The connected monitors `spec` selects, else the `main` role's monitor if
/// connected (widgets).
pub fn widget_monitors(spec: &str, monitors: &[Monitor], roles: &Roles) -> Vec<String> {
    let mut targets: Vec<String> = monitors
        .iter()
        .filter(|m| roles.selects(spec, m))
        .map(|m| m.name.clone())
        .collect();
    if targets.is_empty() {
        targets = monitors
            .iter()
            .filter(|m| roles.main.as_deref() == Some(m.name.as_str()))
            .map(|m| m.name.clone())
            .collect();
    }
    targets
}

/// `widget_monitors` for the widget `id`: its remembered monitor while
/// connected, else what `spec` (its config key) selects.
pub fn widget_monitors_for(
    id: &str,
    spec: &str,
    monitors: &[Monitor],
    roles: &Roles,
) -> Vec<String> {
    match roles.widgets.get(id) {
        Some(m) if monitors.iter().any(|x| &x.name == m) => vec![m.clone()],
        _ => widget_monitors(spec, monitors, roles),
    }
}

/// What a desktop widget does while only one monitor is connected (166):
/// stay (`show`) or step aside on a crowded laptop screen (`hide`).
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum SingleMonitor {
    #[default]
    Show,
    Hide,
}

impl SingleMonitor {
    /// `targets` (a widget's monitors), or none while hidden on a lone monitor.
    pub fn apply(self, targets: Vec<String>, monitors: &[Monitor]) -> Vec<String> {
        if self == SingleMonitor::Hide && monitors.len() < 2 {
            Vec::new()
        } else {
            targets
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn single_monitor_hides_on_a_lone_monitor_only() {
        let one = [mon("eDP-1", "")];
        let two = [mon("eDP-1", ""), mon("DP-1", "")];
        let t = || vec!["eDP-1".to_string()];
        assert_eq!(SingleMonitor::Hide.apply(t(), &one), Vec::<String>::new());
        assert_eq!(SingleMonitor::Hide.apply(t(), &two), t());
        assert_eq!(SingleMonitor::Show.apply(t(), &one), t());
    }

    fn mon(name: &str, desc: &str) -> Monitor {
        Monitor {
            name: name.into(),
            x: 0,
            width: 1920,
            height: 1080,
            active_ws: 1,
            special_ws: None,
            description: desc.into(),
            ..Default::default()
        }
    }

    #[test]
    fn roles_selects() {
        let roles = Roles {
            main: Some("DP-1".into()),
            comms: None,
            media: None,
            ..Default::default()
        };
        let a = mon("DP-1", "Dell U2720");
        let b = mon("DP-2", "LG Ultra");
        assert!(roles.selects("main", &a));
        assert!(!roles.selects("main", &b));
        assert!(roles.selects("DP-2", &b));
        assert!(roles.selects("desc:LG", &b));
        assert!(!roles.selects("desc:LG", &a));
        // A role with an empty slot selects nothing.
        assert!(!roles.selects("comms", &a));
        assert!(!roles.selects("comms", &b));
    }

    #[test]
    fn roles_select_ordered() {
        let roles = Roles {
            main: Some("DP-1".into()),
            comms: None,
            media: Some("DP-2".into()),
            ..Default::default()
        };
        let ms = [
            mon("DP-1", "Dell U2720"),
            mon("DP-2", "LG Ultra"),
            mon("DP-3", "LG Ultra"),
        ];
        let s = |v: &[&str]| {
            let v: Vec<String> = v.iter().map(|s| s.to_string()).collect();
            roles.select_ordered(&v, &ms)
        };
        assert_eq!(s(&[]), Vec::<String>::new());
        // Spec order, not monitor order; each monitor once.
        assert_eq!(s(&["DP-3", "main", "media"]), vec!["DP-3", "DP-1", "DP-2"]);
        assert_eq!(
            s(&["desc:LG", "DP-2", "main"]),
            vec!["DP-2", "DP-3", "DP-1"]
        );
        // Unknown, disconnected and empty roles select nothing.
        assert_eq!(s(&["comms", "HDMI-A-1", "DP-1"]), vec!["DP-1"]);
    }

    #[test]
    fn monitor_matches() {
        let m = Monitor {
            name: "DP-1".into(),
            x: 0,
            width: 1,
            height: 1,
            active_ws: 1,
            special_ws: None,
            description: "AOC U34".into(),
            ..Default::default()
        };
        assert!(m.matches("DP-1"));
        assert!(!m.matches("DP"));
        assert!(m.matches("desc:AOC"));
        assert!(!m.matches("desc:Dell"));
    }
}

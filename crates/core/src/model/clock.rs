use serde::{Deserialize, Serialize};

/// The big clock's desktop widget (163).
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ClockWidgetInfo {
    pub enable: bool,
    pub monitor: String,
    /// `monitor` resolved to connected monitor names.
    pub monitors: Vec<String>,
    /// `covered`, `busy` or `off`.
    pub follow: String,
    /// As configured (roles, ports, `desc:`); empty = every monitor.
    pub follow_monitors: Vec<String>,
    /// `follow_monitors` resolved to connected monitor names, in order.
    pub follow_targets: Vec<String>,
    /// Moves slowly around its place against burn-in (off by default).
    pub drift: bool,
}

impl Default for ClockWidgetInfo {
    fn default() -> Self {
        ClockWidgetInfo {
            enable: false,
            monitor: "main".into(),
            monitors: Vec::new(),
            follow: "busy".into(),
            follow_monitors: Vec::new(),
            follow_targets: Vec::new(),
            drift: false,
        }
    }
}

/// The big clock: its widget and whether a mode hides it.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ClockInfo {
    pub widget: ClockWidgetInfo,
    pub hidden: bool,
}

crate::part!(ClockInfo = "clock");

//! The big clock's monitors and mode visibility.

use spectra_core::model::{ClockInfo, ClockWidgetInfo, Monitor, Roles, widget_monitors_for};

use crate::Config;

pub fn clock_info(cfg: &Config, monitors: &[Monitor], roles: &Roles, hidden: bool) -> ClockInfo {
    let w = &cfg.widget;
    ClockInfo {
        widget: ClockWidgetInfo {
            enable: w.enable,
            monitor: w.monitor.clone(),
            monitors: w.single_monitor.apply(
                widget_monitors_for("clock", &w.monitor, monitors, roles),
                monitors,
            ),
            follow: w.follow.as_str().into(),
            follow_monitors: w.follow_monitors.clone(),
            follow_targets: roles.select_ordered(&w.follow_monitors, monitors),
            drift: w.drift,
        },
        hidden,
    }
}

//! Target monitors and mode visibility for the OSD.

use spectra_core::model::{Monitor, OsdInfo, Roles};

use crate::Config;

pub fn osd_info(cfg: &Config, monitors: &[Monitor], roles: &Roles, hidden: bool) -> OsdInfo {
    // "focused" and "all" are the shell's to resolve; a spec matching nothing
    // also stays empty, and the shell then falls back to the focused monitor.
    let targets = match cfg.monitor.as_str() {
        "all" | "focused" => Vec::new(),
        spec => monitors
            .iter()
            .filter(|m| roles.selects(spec, m))
            .map(|m| m.name.clone())
            .collect(),
    };
    OsdInfo {
        enable: cfg.enable,
        entries: cfg.slot.as_ref().unwrap_or(&cfg.entries).clone(),
        hide_delay_ms: cfg.hide_delay_ms,
        monitor: cfg.monitor.clone(),
        monitors: targets,
        hidden,
        look: cfg.look,
        orientation: cfg.orientation,
        hover: cfg.hover,
    }
}

//! Per-monitor lock views and password-field monitors.

use spectra_core::model::{LockInfo, Monitor, Roles};

use crate::Config;

/// Does `spec` (role, port or `desc:`) select `m`?
fn applies(spec: &str, m: &Monitor, roles: &Roles) -> bool {
    match roles.slot(spec) {
        Some(slot) => slot == Some(m.name.as_str()),
        None => m.matches(spec),
    }
}

pub fn lock_info(cfg: &Config, monitors: &[Monitor], roles: &Roles) -> LockInfo {
    let base = cfg.base();
    let map = monitors
        .iter()
        .map(|m| {
            let view = match cfg.monitors.iter().find(|o| applies(&o.matcher, m, roles)) {
                Some(o) => o.apply(&base),
                None => base.clone(),
            };
            (m.name.clone(), view)
        })
        .collect();
    // "all" and "focused" are the shell's to resolve; a spec matching nothing
    // also stays empty, and the shell then shows the field everywhere.
    let input_monitors = match cfg.input.as_str() {
        "all" | "focused" => Vec::new(),
        spec => monitors
            .iter()
            .filter(|m| applies(spec, m, roles))
            .map(|m| m.name.clone())
            .collect(),
    };
    LockInfo {
        enable: cfg.enable,
        default: base,
        monitors: map,
        input: cfg.input.clone(),
        input_monitors,
        pam_dir: cfg.pam_dir.clone(),
        animation: cfg.animation,
        lock_from: cfg.lock_from,
        unlock_to: cfg.unlock_to,
        animation_look: cfg.animation_look,
        layout: cfg.layout,
        debug: cfg.debug,
        widgets: cfg.widgets,
        privacy: {
            let mut p = spectra_core::model::lock_privacy_defaults();
            p.extend(cfg.privacy.iter().map(|(k, v)| (k.clone(), *v)));
            p
        },
        battery: cfg.battery,
        upower: cfg.upower,
        at_start: cfg.enable && cfg.at_start,
        fingerprint_fresh_ms: cfg.fingerprint_fresh_ms,
    }
}

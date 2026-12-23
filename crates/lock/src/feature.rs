//! The lockscreen as a daemon feature: logind for the lock before sleep,
//! UPower for the battery entry, the once-per-session lock at start.

use std::future::Future;
use std::path::PathBuf;
use std::time::Duration;

use spectra_core::bus::Event;
use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::{FingerprintMode, LockAtOnce, LockFingerprint, LockInfo, LockRequest};
use spectra_core::reactions::{NoParams, Registry};
use spectra_core::rt::time::timeout;

use crate::{Config, Sleep, at_start_marker, fingerprint, logind, run_probed, upower};

pub struct LockFeature(pub Config);

impl Feature for LockFeature {
    fn name(&self) -> &'static str {
        "lock"
    }

    spectra_core::parts!(LockInfo, LockRequest, LockAtOnce, LockFingerprint);

    fn reactions(&self) -> Registry {
        Registry::new()
            .setting(
                "privacy.lock",
                "Lock screen entries show at most a glance (read by the shell)",
                false,
            )
            .condition::<NoParams>(
                "lock.locked",
                "The session is locked (as the shell reports it)",
                |_, e| match e {
                    Event::LockChanged(b) => Some(*b),
                    _ => None,
                },
            )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let mut cfg = self.0;
        // Only the daemon's start may lock, never a config reload.
        cfg.first_start = ctx.first;
        let upower = upower_probe(&cfg);
        if cfg.enable && cfg.at_start && cfg.first_start {
            let runtime = std::env::var_os("XDG_RUNTIME_DIR").map(PathBuf::from);
            let instance = std::env::var("HYPRLAND_INSTANCE_SIGNATURE").ok();
            cfg.at_start_marker = at_start_marker(runtime.as_deref(), instance.as_deref());
            if cfg.at_start_marker.is_none() {
                eprintln!(
                    "lock: at_start: XDG_RUNTIME_DIR or HYPRLAND_INSTANCE_SIGNATURE unset; locking at every daemon start"
                );
            }
        }
        // A disabled lock asks for no finger either.
        let finger = if cfg.enable {
            cfg.fingerprint
        } else {
            FingerprintMode::Off
        };
        Ok(vec![
            Box::pin(run_probed(ctx.bus.clone(), cfg, sleep(), upower)),
            Box::pin(fingerprint::run(
                ctx.bus.clone(),
                finger,
                fingerprint::fprintd::probe,
                fingerprint::watches(),
            )),
        ])
    }
}

/// logind for the lock before sleep. A hung system bus must not stall the
/// lock (or `spectra lock --wait`): the lock task waits for it, never the
/// daemon's start.
async fn sleep() -> Option<Sleep> {
    match timeout(Duration::from_secs(5), logind::connect()).await {
        Ok(Ok(s)) => Some(s),
        Ok(Err(e)) => {
            eprintln!("lock: no logind ({e}); no lock before sleep");
            None
        }
        Err(_) => {
            eprintln!("lock: no logind (timed out); no lock before sleep");
            None
        }
    }
}

/// Whether UPower is there for the battery card: asked only when an entry
/// list has "battery"; a bus that fails or hangs (3 s) counts as there.
fn upower_probe(cfg: &Config) -> impl Future<Output = bool> + use<> {
    let wanted = cfg.entries.iter().any(|e| e == "battery")
        || cfg
            .monitors
            .iter()
            .any(|o| o.entries.iter().flatten().any(|e| e == "battery"));
    async move {
        if !wanted {
            return true;
        }
        match timeout(Duration::from_secs(3), upower::present()).await {
            Ok(Ok(true)) => true,
            Ok(Ok(false)) => {
                eprintln!("lock: no UPower on the system bus; battery card shows only the phone");
                false
            }
            Ok(Err(e)) => {
                eprintln!("lock: UPower probe failed ({e}); UPower assumed");
                true
            }
            Err(_) => true,
        }
    }
}

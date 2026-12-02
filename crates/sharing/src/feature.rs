//! Screen sharing as a daemon feature: the share tracker and the portal's
//! streams (pw-dump, read-only).

use spectra_core::bus::Event;
use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::reactions::{NoParams, Registry};

use crate::{Config, portal, run};

pub struct SharingFeature(pub Config);

/// A mixed share (window and screen) is a screen share (130).
fn window_only(s: &spectra_core::model::Sharing) -> bool {
    s.window && s.monitors.is_empty() && s.workspaces.is_empty()
}

impl Feature for SharingFeature {
    fn name(&self) -> &'static str {
        "sharing"
    }

    spectra_core::parts!(spectra_core::model::ShareIndicator);

    fn reactions(&self) -> Registry {
        Registry::new()
            .condition::<NoParams>(
                "sharing.active",
                "A screen share is on (after its show delay)",
                |_, e| match e {
                    Event::SharingChanged(s) => Some(s.is_some()),
                    _ => None,
                },
            )
            .condition::<NoParams>(
                "sharing.window_only",
                "Only windows are shared (no monitor, region or workspace)",
                |_, e| match e {
                    Event::SharingChanged(s) => Some(s.as_ref().is_some_and(window_only)),
                    _ => None,
                },
            )
            .condition::<NoParams>(
                "sharing.held",
                "A share is starting, on or just over (the privacy hold: from its first moment until the hide delay after the last one)",
                |_, e| match e {
                    Event::ShareHold(b) => Some(*b),
                    _ => None,
                },
            )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        Ok(vec![
            Box::pin(run(ctx.bus.clone(), self.0)),
            Box::pin(portal::watch(ctx.bus.clone())),
        ])
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn only_windows_are_a_window_share() {
        let w = spectra_core::model::Sharing {
            window: true,
            ..Default::default()
        };
        assert!(super::window_only(&w));
        let mixed = spectra_core::model::Sharing {
            monitors: vec!["DP-1".into()],
            ..w.clone()
        };
        assert!(!super::window_only(&mixed));
        let ws = spectra_core::model::Sharing {
            workspaces: vec!["2".into()],
            ..w
        };
        assert!(!super::window_only(&ws));
    }
}

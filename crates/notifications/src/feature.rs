//! Notifications as a daemon feature: the history in `notifications.json`,
//! images in the cache.

use spectra_core::feature::{Ctx, Feature, Task};
use spectra_core::model::{DndChange, Notif, NotificationsInfo};
use spectra_core::reactions::Registry;

use crate::{Config, run};

pub struct NotificationsFeature(pub Config);

/// `notifications.dnd`: do not disturb on, off or toggled.
#[derive(serde::Deserialize, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct DndParams {
    /// `"on"`, `"off"` or `"toggle"`.
    pub set: DndChange,
}

impl Feature for NotificationsFeature {
    fn name(&self) -> &'static str {
        "notifications"
    }

    spectra_core::parts!(NotificationsInfo, Vec<Notif>);

    fn reactions(&self) -> Registry {
        Registry::new()
            .setting(
                "privacy.notifications",
                "No popups and no history panel (a share)",
                false,
            )
            .setting(
                "notifications.dnd",
                "Do not disturb while held; the user's own switch again after",
                false,
            )
            .action::<DndParams>(
                "notifications.dnd",
                "Do not disturb on, off or toggled, as `spectra dnd`",
            )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        let state = ctx.dirs.state("notifications.json")?;
        let images = ctx.dirs.cache("notif-images")?;
        Ok(vec![Box::pin(run(ctx.bus.clone(), self.0, state, images))])
    }
}

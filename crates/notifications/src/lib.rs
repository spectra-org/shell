//! Notification server module: `org.freedesktop.Notifications` on the
//! session bus, popups with expiry, persisted history, do not disturb.
//!
//! `server` is the D-Bus side, `store` the pure popup/history logic,
//! `policy` the rules and DND, `run` the module loop that ties them together.

pub mod feature;
pub use feature::NotificationsFeature;

pub mod images;
pub mod policy;
mod run;
pub mod server;
pub mod store;

use serde::Deserialize;
use spectra_core::model::{FocusHow, HistoryInfo};

use policy::rules::Rule;

pub use run::{run, serve};

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default)]
pub struct Config {
    /// Run the notification server (off by default; stop Caelestia first).
    pub enable: bool,
    /// How long a popup stays, in ms, when the app sets no timeout (critical ones stay).
    pub default_timeout_ms: u64,
    /// `[[notifications.rules]]`: per-app rules; the first whose keys all match decides.
    pub rules: Vec<Rule>,
    /// `[notifications.history]`: the panel's look and place.
    pub history: HistoryInfo,
    /// How a click brings the app's window.
    pub focus: FocusHow,
    /// Inline replies (`inline-reply`): a Reply button on cards that offer
    /// one (KDE Connect's messages), turning into a text field.
    pub reply: bool,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            enable: false,
            default_timeout_ms: 5000,
            rules: Vec::new(),
            history: HistoryInfo::default(),
            focus: FocusHow::default(),
            reply: true,
        }
    }
}

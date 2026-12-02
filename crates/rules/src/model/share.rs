//! `[privacy.share]` (130): what a share hides, as one list over the
//! sharing preset's settings, and what one share may change for itself.

use serde::{Deserialize, Serialize};

/// A group of the sharing preset's privacy settings, in the user's words.
#[derive(
    Clone,
    Copy,
    Debug,
    Deserialize,
    Serialize,
    PartialEq,
    Eq,
    PartialOrd,
    Ord,
    Hash,
    schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum ShareItem {
    /// Popups hidden and do not disturb held.
    Notifications,
    /// The music app's track, artist and cover.
    Music,
    /// Calendar event names (busy only).
    Calendar,
    /// Private wallpapers; a safe one is shown.
    Wallpaper,
    /// The lock screen's entries at a glance.
    Lock,
    /// The vault's rows and accounts.
    Passwords,
}

impl ShareItem {
    /// Every item, in card order.
    pub const ALL: [ShareItem; 6] = [
        ShareItem::Notifications,
        ShareItem::Music,
        ShareItem::Calendar,
        ShareItem::Wallpaper,
        ShareItem::Lock,
        ShareItem::Passwords,
    ];

    pub fn name(self) -> &'static str {
        match self {
            ShareItem::Notifications => "notifications",
            ShareItem::Music => "music",
            ShareItem::Calendar => "calendar",
            ShareItem::Wallpaper => "wallpaper",
            ShareItem::Lock => "lock",
            ShareItem::Passwords => "passwords",
        }
    }

    pub fn parse(s: &str) -> Option<ShareItem> {
        ShareItem::ALL.into_iter().find(|i| i.name() == s)
    }
}

/// What a window-only share hides.
#[derive(Clone, Copy, Debug, Default, Deserialize, Serialize, PartialEq, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum WindowShares {
    /// The same as any share (`hide`).
    #[default]
    Same,
    /// Only `hide_for_window`: Spectra's popups and widgets are not in a
    /// window capture (Hyprland 0.57.1; not a promise).
    Relaxed,
}

/// `[privacy]`.
#[derive(Clone, Debug, Default, Deserialize, Serialize, PartialEq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Privacy {
    /// `[privacy.share]`: what a screen share hides.
    pub share: SharePrivacy,
}

/// `[privacy.share]`: what a screen share hides (sugar over the sharing
/// preset). An item left out of `hide` is a privacy warning; a
/// `[modes.privacy]` set key still wins key by key.
#[derive(Clone, Debug, Deserialize, Serialize, PartialEq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct SharePrivacy {
    /// Hidden from every share. Default: all.
    pub hide: Vec<ShareItem>,
    /// May be shown or hidden for one share (the share card, the
    /// `spectra:sharePrivacy` key, `spectra privacy`); the rest is locked
    /// to `hide`. Default: all but lock and passwords.
    pub live: Vec<ShareItem>,
    /// A window-only share hides the same (`same`), or only
    /// `hide_for_window` (`relaxed`).
    pub window_shares: WindowShares,
    /// Hidden from a window-only share with `window_shares = "relaxed"`.
    pub hide_for_window: Vec<ShareItem>,
}

impl Default for SharePrivacy {
    fn default() -> Self {
        Self {
            hide: ShareItem::ALL.to_vec(),
            live: vec![
                ShareItem::Notifications,
                ShareItem::Music,
                ShareItem::Calendar,
                ShareItem::Wallpaper,
            ],
            window_shares: WindowShares::Same,
            hide_for_window: vec![ShareItem::Passwords],
        }
    }
}

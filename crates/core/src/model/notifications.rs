use serde::{Deserialize, Serialize};

/// A notification's urgency, as the sender sets it.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Urgency {
    Low,
    #[default]
    Normal,
    Critical,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct NotifAction {
    pub key: String,
    pub label: String,
}

/// A desktop notification.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Notif {
    pub id: u32,
    pub app: String,
    pub summary: String,
    pub body: String,
    pub icon: String,
    pub image: Option<String>,
    pub urgency: Urgency,
    pub actions: Vec<NotifAction>,
    /// Unix seconds.
    pub time: u64,
    #[serde(default)]
    pub desktop_entry: Option<String>,
    #[serde(default)]
    pub category: Option<String>,
    /// The `x-kde-reply-placeholder-text` hint: the reply field's
    /// placeholder when the notification offers `inline-reply`.
    #[serde(default)]
    pub reply_placeholder: Option<String>,
    /// The device it was forwarded from (KDE Connect's
    /// `x-kdeconnect-source-device` hint, 175): the card names it.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub origin: Option<String>,
}

/// The text of an inline reply. Its Debug form hides it, so a reply never
/// reaches a log.
#[derive(Clone, PartialEq, Eq, Deserialize)]
#[serde(transparent)]
pub struct ReplyText(String);

impl ReplyText {
    pub fn new(text: impl Into<String>) -> Self {
        Self(text.into())
    }

    pub fn as_str(&self) -> &str {
        &self.0
    }
}

impl std::fmt::Debug for ReplyText {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "ReplyText({} bytes)", self.0.len())
    }
}

/// How the notification history panel lays out its entries: one big card
/// per app stacked, fanned out on a click (default), Caelestia's
/// picture-led app groups in a dark well, one card per app that opens
/// on a click, a timeline with search, app filter chips with
/// critical entries pinned.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum HistoryLook {
    #[default]
    Stacks,
    Caelestia,
    Cards,
    Timeline,
    Filters,
}

/// Where the history panel sits: a drawer joined to the right screen
/// edge (default), or a card floating off it.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum HistoryPlace {
    #[default]
    Drawer,
    Float,
}

/// When a history card shows its actions and its ×: always, a compact
/// row of chips under each card that has actions (default; one tap away,
/// also without hover), or only while the pointer is over the card.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum HistoryActions {
    #[default]
    Always,
    Hover,
}

/// `[notifications.history]`.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct HistoryInfo {
    pub look: HistoryLook,
    pub place: HistoryPlace,
    /// The cards' actions and × (the stacks look): `"always"` or `"hover"`.
    pub actions: HistoryActions,
    /// Desktop ids whose notifications the history splits per image (one
    /// group per website), on top of the apps whose desktop file has
    /// Category WebBrowser.
    pub split_by_image: Vec<String>,
    /// Desktop ids never split per image (wins over both).
    pub no_split: Vec<String>,
    /// Keep a clicked (activated) notification in history (default: removed).
    pub keep_clicked: bool,
    /// Keep a popup closed with × in history (default: removed).
    pub keep_dismissed: bool,
}

/// Notification settings the shell needs, and do not disturb.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct NotificationsInfo {
    pub history: HistoryInfo,
    /// Do not disturb: no popups but critical ones; history still stores.
    pub dnd: bool,
    /// `[notifications] reply`: cards offer inline replies.
    #[serde(default)]
    pub reply: bool,
}

/// A client's do-not-disturb request.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum DndChange {
    On,
    Off,
    Toggle,
}

impl DndChange {
    /// The state after this change to `current`.
    pub fn apply(self, current: bool) -> bool {
        match self {
            DndChange::On => true,
            DndChange::Off => false,
            DndChange::Toggle => !current,
        }
    }
}

/// How a click on a notification brings its app's window.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum FocusHow {
    /// Focus the window; Hyprland goes to its workspace (default).
    #[default]
    Switch,
    /// Move it to the current workspace first, then focus it.
    Bring,
    /// Focus nothing.
    None,
}

/// Focus the window of a notification's app. `pid`: the sender's
/// process (D-Bus), `classes`: what the shell knows of the app (desktop
/// entry StartupWMClass, desktop id, app name). Matched in crates/hyprland.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct FocusRequest {
    pub pid: Option<u32>,
    pub classes: Vec<String>,
    pub how: FocusHow,
}

crate::part!(NotificationsInfo = "notifications");

crate::part!(Vec<Notif> = "popups");

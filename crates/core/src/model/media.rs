use serde::{Deserialize, Serialize};

fn default_media_look() -> String {
    "app".into()
}

fn default_true() -> bool {
    true
}

/// Media widget configuration.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct MediaWidgetInfo {
    pub enable: bool,
    pub monitor: String,
    pub monitors: Vec<String>,
    pub position: String,
    pub size: u32,
    pub show_idle: bool,
    /// `covered`, `busy` or `off`.
    pub follow: String,
    /// As configured (roles, ports, `desc:`); empty = every monitor.
    pub follow_monitors: Vec<String>,
    /// `follow_monitors` resolved to connected monitor names, in order.
    pub follow_targets: Vec<String>,
    /// `float` or `dock`.
    pub place: String,
    /// `panel` or `card`.
    pub dock: String,
    /// `bubbles` (default), `header`, `tabs`, `chips`, `dots`,
    /// `below` or `pill`.
    pub switcher: String,
    /// `app` (default), `cover` or `lyrics`.
    #[serde(default = "default_media_look")]
    pub look: String,
    /// The own player's current synced lyric line in the widget.
    #[serde(default = "default_true")]
    pub lyrics: bool,
    /// A shuffle button for the own player; off by default.
    #[serde(default)]
    pub shuffle: bool,
    /// A book's seek bar: `chapter` (default), `book`, `plain`, `auto`
    /// or `marked`.
    #[serde(default = "default_spoken_bar")]
    pub spoken_bar: String,
}

fn default_spoken_bar() -> String {
    "chapter".into()
}

impl Default for MediaWidgetInfo {
    fn default() -> Self {
        MediaWidgetInfo {
            enable: true,
            monitor: "media".into(),
            monitors: Vec::new(),
            position: "bottom-right".into(),
            size: 360,
            show_idle: false,
            follow: "covered".into(),
            follow_monitors: Vec::new(),
            follow_targets: Vec::new(),
            place: "float".into(),
            dock: "panel".into(),
            switcher: "bubbles".into(),
            look: default_media_look(),
            lyrics: true,
            shuffle: false,
            spoken_bar: default_spoken_bar(),
        }
    }
}

/// Media configuration and derived flags.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct MediaInfo {
    pub enable: bool,
    pub player: String,
    pub prefer: Vec<String>,
    pub widget: MediaWidgetInfo,
    pub hidden: bool,
    pub pause: bool,
}

impl Default for MediaInfo {
    fn default() -> Self {
        MediaInfo {
            enable: true,
            player: "follow".into(),
            prefer: Vec::new(),
            widget: MediaWidgetInfo::default(),
            hidden: false,
            pause: false,
        }
    }
}

crate::part!(MediaInfo = "media");

/// A rule's one-shot for the shell's players (127): `pause` (every playing
/// player) or `play` (the active one); acted on once per new `id`.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct MediaRequest {
    pub id: u64,
    pub action: String,
}

crate::part!(MediaRequest = "media_request");

//! Media module: validates `[media]`, resolves the widget monitors, mode
//! visibility and the pause flag, and publishes `MediaInfoChanged`.

pub mod feature;
pub use feature::MediaFeature;

pub mod resolve;

use std::collections::BTreeMap;
use std::future::Future;

use anyhow::{anyhow, bail};
use serde::Deserialize;
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{
    DockLook, Follow, MediaInfo, Monitor, Place, Roles, check_follow_monitors, check_place,
};
pub use spectra_core::model::{ModeView, Position};
use spectra_core::rt::sync::broadcast::error::RecvError;

/// Which player the media widget shows.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Player {
    /// The one playing now; if none plays, the one that played last.
    Follow,
    /// The first open player in `prefer`, else as `follow`.
    Prefer,
}

/// The widget's look.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Look {
    /// The cover blurred behind the top, a big cover and title.
    Cover,
    /// Like the music app's now playing (default).
    #[default]
    App,
    /// The synced lyric lines first.
    Lyrics,
}

impl Look {
    pub fn as_str(self) -> &'static str {
        match self {
            Look::Cover => "cover",
            Look::App => "app",
            Look::Lyrics => "lyrics",
        }
    }
}

/// The seek bar while Spectra's own player plays a book with chapters.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum SpokenBar {
    /// Over the current chapter (its elapsed and left), a thin book line
    /// beside it (default).
    #[default]
    Chapter,
    /// Over the whole book with a tick per chapter.
    Book,
    /// Over the whole book, no ticks.
    Plain,
    /// `book` up to 20 chapters, else `chapter`.
    Auto,
    /// Over the whole book, the current chapter's span marked.
    Marked,
}

impl SpokenBar {
    pub fn as_str(self) -> &'static str {
        match self {
            SpokenBar::Chapter => "chapter",
            SpokenBar::Book => "book",
            SpokenBar::Plain => "plain",
            SpokenBar::Auto => "auto",
            SpokenBar::Marked => "marked",
        }
    }
}

/// How the widget switches between players.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Switcher {
    /// The player as the section header, a menu of players.
    Header,
    /// Slim tabs, the shown one labelled.
    Tabs,
    /// Overlapping app bubbles on the cover (default).
    #[default]
    Bubbles,
    /// A chip per player on top.
    Chips,
    /// A dot per player under the card, arrows and the wheel.
    Dots,
    /// The other players as mini rows below.
    Below,
    /// The player line as a pill opening a list.
    Pill,
}

impl Switcher {
    pub fn as_str(self) -> &'static str {
        match self {
            Switcher::Header => "header",
            Switcher::Tabs => "tabs",
            Switcher::Bubbles => "bubbles",
            Switcher::Chips => "chips",
            Switcher::Dots => "dots",
            Switcher::Below => "below",
            Switcher::Pill => "pill",
        }
    }
}

/// `[media.widget]`: the desktop media widget.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct WidgetConfig {
    /// Off: no media widget.
    pub enable: bool,
    /// Its home monitor: a role (`main`, `secondary`, `left-of-main` ...), a
    /// `model:`/`serial:`/`make:`/`desc:` spec or a connector; falls back to
    /// the main monitor. A default: "Show on" (right-click) is remembered.
    pub monitor: String,
    pub position: Position,
    /// Card width in px, 160-1200.
    #[schemars(range(min = 160, max = 1200))]
    pub size: u32,
    /// Also shown while no player exists (otherwise hidden).
    pub show_idle: bool,
    pub follow: Follow,
    /// Monitors (roles, ports or `desc:`) it may move to, in order; empty:
    /// home, then every monitor left to right.
    pub follow_monitors: Vec<String>,
    /// On the desktop or docked to the edge of `position`.
    pub place: Place,
    /// The docked shape.
    pub dock: DockLook,
    /// The player switcher.
    pub switcher: Switcher,
    /// The look.
    pub look: Look,
    /// Show Spectra's own player's current synced lyric line.
    pub lyrics: bool,
    /// A shuffle button for Spectra's own player (off by default).
    pub shuffle: bool,
    /// The seek bar for a book with chapters.
    pub spoken_bar: SpokenBar,
    /// While only one monitor is connected (a laptop alone): `show` (default)
    /// or `hide` (a crowded small screen); back with a second monitor.
    pub single_monitor: spectra_core::model::SingleMonitor,
}

impl Default for WidgetConfig {
    fn default() -> Self {
        Self {
            enable: true,
            monitor: "media".into(),
            position: Position::BottomRight,
            size: 360,
            show_idle: false,
            follow: Follow::Covered,
            follow_monitors: Vec::new(),
            place: Place::Float,
            dock: DockLook::Panel,
            switcher: Switcher::default(),
            look: Look::default(),
            lyrics: true,
            shuffle: false,
            spoken_bar: SpokenBar::Chapter,
            single_monitor: Default::default(),
        }
    }
}

/// `[media]`: MPRIS players in the widget.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Off: no media widget or media key actions.
    pub enable: bool,
    pub player: Player,
    /// MPRIS identities (e.g. `"YT Music"`) for `player = "prefer"`; the
    /// first open one wins.
    pub prefer: Vec<String>,
    /// Pause while locked; on unlock only what Spectra paused resumes.
    pub pause_on_lock: bool,
    /// Pause while idle has the screens off; resumes on wake.
    pub pause_on_idle: bool,
    pub widget: WidgetConfig,
    /// Per mode (`gaming`, `sharing`, `locked` or one of `[modes.<name>]`):
    /// `"normal"` or `"hidden"`.
    pub modes: BTreeMap<String, ModeView>,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            enable: true,
            player: Player::Follow,
            prefer: Vec::new(),
            pause_on_lock: false,
            pause_on_idle: false,
            widget: WidgetConfig::default(),
            modes: BTreeMap::new(),
        }
    }
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        self.validate_inner().map_err(|e| anyhow!("media: {e}"))
    }

    fn validate_inner(&self) -> anyhow::Result<()> {
        if self.prefer.iter().any(|p| p.is_empty()) {
            bail!("prefer: player names must not be empty");
        }
        if self.player == Player::Prefer && self.prefer.is_empty() {
            bail!("prefer: player = \"prefer\" needs at least one player name");
        }
        let m = &self.widget.monitor;
        if m.is_empty() || m == "desc:" {
            bail!("widget.monitor {m:?} must be a role, a port or a desc: spec");
        }
        if !(160..=1200).contains(&self.widget.size) {
            bail!("widget.size must be 160-1200, got {}", self.widget.size);
        }
        check_follow_monitors(&self.widget.follow_monitors).map_err(|e| anyhow!(e))?;
        check_place(self.widget.place, self.widget.position).map_err(|e| anyhow!(e))?;
        for k in self.modes.keys() {
            if spectra_core::model::Mode::parse(k).is_err() {
                bail!("modes: {k:?} is not a mode name");
            }
        }
        Ok(())
    }
}

fn compute(
    cfg: &Config,
    monitors: &[Monitor],
    roles: &Option<Roles>,
    settings: &spectra_core::reactions::Settings,
    screens_off: bool,
) -> MediaInfo {
    // Until roles are known no spec can resolve: leave the monitors empty.
    let r = roles.clone().unwrap_or_default();
    let ms = if roles.is_some() { monitors } else { &[] };
    resolve::media_info(cfg, ms, &r, settings, screens_off)
}

pub fn run(bus: Bus, cfg: Config) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut monitors: Vec<Monitor> = Vec::new();
        let mut roles: Option<Roles> = None;
        let mut settings = spectra_core::reactions::Settings::new();
        let mut screens_off = false;
        let mut request = spectra_core::model::MediaRequest::default();
        let mut last = compute(&cfg, &monitors, &roles, &settings, screens_off);
        bus.publish(Event::slice(last.clone()));
        loop {
            match rx.recv().await {
                Ok(Event::WindowsChanged(s)) => monitors = s.monitors,
                Ok(Event::RolesChanged(r)) => roles = Some(r),
                Ok(Event::Settings { feature, values }) if feature == "media" => settings = values,
                Ok(Event::Dpms(on)) => screens_off = !on,
                Ok(Event::Action { kind, .. }) if kind == "media.pause" || kind == "media.play" => {
                    request.id += 1;
                    request.action = kind.trim_start_matches("media.").into();
                    bus.publish(Event::slice(request.clone()));
                    continue;
                }
                Ok(_) => continue,
                Err(RecvError::Lagged(n)) => eprintln!("media: bus lagged, skipped {n} events"),
                Err(RecvError::Closed) => return Ok(()),
            }
            let next = compute(&cfg, &monitors, &roles, &settings, screens_off);
            if next != last {
                last = next.clone();
                bus.publish(Event::slice(next));
            }
        }
    }
}

#[cfg(test)]
mod tests;

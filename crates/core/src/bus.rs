use crate::rt::sync::broadcast;

use std::sync::Arc;

use crate::protocol::ClientMsg;

use crate::model::{
    BrightnessChange, CastKind, Exposure, FocusRequest, Game, GameQuery, GameReply, GameSession,
    LauncherInfo, Mode, ModeStatus, Notif, Roles, Sharing, Snapshot, WallpaperList,
    WeatherForecast, WindowLook,
};
use crate::slice::Slice;

#[derive(Clone, Debug, PartialEq)]
pub enum Event {
    /// A client's request for a feature; the feature that owns it acts.
    Client(ClientMsg),
    /// A feature's part of `state` changed.
    Slice(Slice),
    /// The parts' defaults, published with the features' start; never
    /// replaces a part already known.
    Defaults(Vec<Slice>),
    WindowsChanged(Snapshot),
    GameChanged(Option<Game>),
    /// The game session: set while a game is on screen and through the
    /// grace after it left; `None` once it ended.
    GameSessionChanged(Option<GameSession>),
    ModesChanged(Vec<Mode>),
    /// Every listed mode with its setting and reason, when any of it changed
    /// (`modes@1`, 198).
    ModeStatesChanged(Arc<Vec<ModeStatus>>),
    /// One `screencastv2` line: the monitor (monitor and region shares), the
    /// workspace name (workspace shares) or the window's address (window
    /// shares, when the title matched exactly one window; never the title).
    Screencast {
        on: bool,
        kind: CastKind,
        monitor: Option<String>,
        workspace: Option<String>,
        window: Option<String>,
    },
    /// A shared window's corners and border, at its start and
    /// after Hyprland reloads its config.
    ShareWindowLook {
        address: String,
        look: WindowLook,
    },
    SharingChanged(Option<Sharing>),
    /// Privacy hold: true the moment a share starts, false only after all shares
    /// stayed off for the hide delay.
    ShareHold(bool),
    RolesChanged(Roles),
    HistoryChanged(Arc<Vec<Notif>>),
    /// Focus the window of a notification's app (crates/hyprland).
    FocusApp(FocusRequest),
    LauncherChanged(Arc<LauncherInfo>),
    /// Which monitors a share exposes.
    ShareExposure(Exposure),
    WallpaperListChanged(Arc<WallpaperList>),
    /// A client asked to lock now.
    LockRequest,
    /// The shell reports whether the session is locked.
    LockChanged(bool),
    /// xdg-desktop-portal-hyprland's running screencast streams (from
    /// pw-dump): a Hyprland "stop" with a stream still running is a still
    /// screen, not an end.
    ShareStreams(u32),
    /// Hourly and daily forecast; not part of `state`.
    WeatherForecastChanged(Arc<WeatherForecast>),
    /// Something is held that must go out before the daemon stops. Before
    /// stopping the modules the daemon then publishes `Flush` and waits (a
    /// few seconds at most) for `FlushHold(false)`.
    FlushHold(bool),
    /// The modules are about to stop or restart: send what is held now.
    Flush,
    /// spectra itself is about to copy these monitors' screens (picker,
    /// monitor grab) or these windows (Hyprland addresses; the share
    /// picker's thumbnails): their screencasts starting soon are its own,
    /// not shares.
    OwnCapture {
        monitors: Vec<String>,
        windows: Vec<String>,
    },
    /// A client asked to change brightness; `monitor` None = all controllable.
    BrightnessSet {
        monitor: Option<String>,
        change: BrightnessChange,
    },
    /// A brightness key with the pointer on `focused`: `[brightness] keys`
    /// picks the screens it changes.
    BrightnessKey {
        focused: Option<String>,
        step: i32,
    },
    /// The keyboard backlight to a level or by steps of its own.
    KbdBrightnessSet(BrightnessChange),
    /// Screens on (true) or off (false).
    Dpms(bool),
    /// Something needs the screens seen (a finger on the lock's reader
    /// while they are off): the idle module turns on what it turned off.
    WakeScreens,
    /// A client asks the gaming module something; `id` pairs the reply.
    GameQuery {
        id: u64,
        query: GameQuery,
    },
    GameReply {
        id: u64,
        reply: Arc<GameReply>,
    },
    /// The daemon restarted its modules with a new config. Published
    /// after the old modules stopped, before the new ones run.
    ConfigReloaded,
    /// The config file on disk is invalid (`Some`; the running config stays)
    /// or fine again (`None`).
    ConfigError(Option<String>),
    /// What the config in use left out; published at every module start.
    ConfigWarnings(Vec<String>),
    /// Something the user should see (a notification from Spectra itself).
    Notice {
        summary: String,
        body: String,
    },
    /// A notice with buttons (`actions`: key, label); a press comes back
    /// as `NoticeInvoked` with the same `tag`.
    NoticeActions {
        summary: String,
        body: String,
        tag: String,
        actions: Vec<(String, String)>,
    },
    /// A button of a `NoticeActions` notice was pressed.
    NoticeInvoked {
        tag: String,
        action: String,
    },
    /// One feature's settings as the active modes resolve them (127),
    /// keys without the feature prefix; published on change.
    Settings {
        feature: String,
        values: crate::reactions::Settings,
    },
    /// The focused window's class (`None`: no window); never its title (009).
    FocusChanged(Option<String>),
    /// The apps recording from a microphone now (PipeWire capture streams:
    /// app names only, never media titles), and those that just started.
    AudioCapture {
        apps: Vec<String>,
        started: Vec<String>,
    },
    /// A feature could not carry out a rule's action (127), e.g. a name
    /// that does not exist yet at runtime; `rule` is the cause's last entry.
    ActionFailed {
        rule: String,
        error: String,
    },
    /// The reactions engine's answer to `ClientMsg::RulesExplain`.
    RulesExplained(Arc<serde_json::Value>),
    /// A `privacy_override` for the reactions engine (130), answered with
    /// `PrivacyReply` of the same id.
    PrivacyRequest {
        id: u64,
        op: crate::protocol::PrivacyOp,
        items: Vec<String>,
        source: String,
    },
    PrivacyReply {
        id: u64,
        reply: Arc<serde_json::Value>,
    },
    /// The battery or the power profile changed (`state.power`), with the
    /// reading before (`None`: the first one); triggers compare the two.
    PowerChanged {
        before: Option<Box<crate::model::PowerInfo>>,
        now: Box<crate::model::PowerInfo>,
    },
    /// The idle dim stage (166 ID1): the panels' backlight down to this
    /// percent of its value (`Some`), or back (`None`); crates/brightness
    /// carries it out.
    Dim(Option<u8>),
    /// Put these workspaces on these monitors (166 DK2: a remembered
    /// layout restored); crates/hyprland carries it out.
    MoveWorkspaces(Vec<crate::model::WorkspaceMove>),
    /// The laptop lid closed (true) or opened (logind's LidClosed, from
    /// crates/power); crates/hyprland turns the panel off or locks (166).
    LidChanged(bool),
    /// The phones changed (`state.connect`, 170), with the state before
    /// (`None`: the first); triggers compare the two.
    ConnectChanged {
        before: Option<Box<crate::model::ConnectInfo>>,
        now: Box<crate::model::ConnectInfo>,
    },
    /// A rule asks a feature to act (127); `cause`: the rules that led here.
    Action {
        kind: String,
        params: serde_json::Value,
        cause: Vec<String>,
    },
    /// A QML plugin's `run` or `stream` (184), with where its output goes;
    /// crates/plugins carries it out.
    PluginCall(crate::model::PluginCall),
}

/// Broadcast bus (capacity 256). A lagged receiver logs the gap and skips
/// ahead; publishers that emit only on change leave its state stale until the
/// next change. Practically unreachable at this capacity.
#[derive(Clone)]
pub struct Bus {
    tx: broadcast::Sender<Event>,
}

impl Bus {
    pub fn new() -> Bus {
        let (tx, _) = broadcast::channel(256);
        Bus { tx }
    }

    /// Publishing with no subscribers is not an error.
    pub fn publish(&self, event: Event) {
        // Every subscriber wakes for every event: the busiest kinds are
        // what a wake storm is made of.
        crate::rt::wakes::count_with(|| format!("bus {}", event_kind(&event)));
        let _ = self.tx.send(event);
    }

    pub fn subscribe(&self) -> broadcast::Receiver<Event> {
        self.tx.subscribe()
    }
}

impl Event {
    /// Publishes a feature's part of `state`.
    pub fn slice<T: crate::slice::Part>(v: T) -> Event {
        Event::Slice(Slice::new(v))
    }

    /// One namespace's settings (`Event::Settings`), as the engine sends
    /// them; for tests and the like.
    pub fn settings<'a>(
        feature: &str,
        values: impl IntoIterator<Item = (&'a str, serde_json::Value)>,
    ) -> Event {
        Event::Settings {
            feature: feature.into(),
            values: values
                .into_iter()
                .map(|(k, v)| (k.to_string(), v))
                .collect(),
        }
    }

    /// The part `T`, if this event publishes it.
    pub fn part<T: crate::slice::Part>(&self) -> Option<&T> {
        match self {
            Event::Slice(s) => s.get(),
            _ => None,
        }
    }
}

impl Default for Bus {
    fn default() -> Self {
        Self::new()
    }
}

/// The event's kind for the wake counters ("Slice music", "Client
/// Lock", "WindowsChanged"); only built while they count.
fn event_kind(e: &Event) -> String {
    let dbg = format!("{e:?}");
    let mut words = dbg
        .split(|c: char| !(c.is_alphanumeric() || c == '_' || c == '.'))
        .filter(|w| !w.is_empty());
    let first = words.next().unwrap_or("?");
    match (first, words.next()) {
        ("Slice" | "Client", Some(second)) => format!("{first} {second}"),
        _ => first.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn event_kinds_name_the_variant_and_a_slice_or_client_message() {
        assert_eq!(event_kind(&Event::LockRequest), "LockRequest");
        assert_eq!(event_kind(&Event::ShareStreams(2)), "ShareStreams");
        assert_eq!(event_kind(&Event::Client(ClientMsg::Lock)), "Client Lock");
        assert_eq!(
            event_kind(&Event::slice(crate::model::Camera::default())),
            "Slice camera"
        );
    }
}

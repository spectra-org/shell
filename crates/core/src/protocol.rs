use std::collections::BTreeMap;
use std::sync::Arc;

use serde::{Deserialize, Serialize};

use crate::bus::Event;
use crate::model::{
    DndChange, FingerprintOp, Game, GameExplain, GameMarks, GameSeen, GameWindows, IdleStage,
    LauncherInfo, Manual, Mode, Notif, OutputSetting, ReplyText, Roles, Sharing, TapEvent,
    WallpaperList, WeatherForecast,
};

mod ops;
pub use ops::{NextcloudOp, PrivacyOp, SetOp};

pub const PROTOCOL_VERSION: u32 = 1;

/// What the daemon knows and clients render: the context every feature
/// shares, and each feature's part under its key (`crate::slice`).
#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct State {
    pub modes: Vec<Mode>,
    pub game: Option<Game>,
    pub sharing: Option<Sharing>,
    pub roles: Roles,
    /// Bumped on every history change so clients know to refetch.
    pub history_rev: u64,
    /// Privacy hold from a share; clients hide notification UI.
    pub share_hold: bool,
    /// Why the config file on disk is not in use; `None` when it is.
    pub config_error: Option<String>,
    /// What the config in use left out, e.g. an unknown bar entry.
    pub config_warnings: Vec<String>,
    #[serde(flatten)]
    pub parts: BTreeMap<&'static str, Arc<serde_json::Value>>,
}

impl State {
    /// Folds an event into the state; returns true if anything changed.
    /// Unrelated events are ignored.
    pub fn apply(&mut self, e: &Event) -> bool {
        match e {
            Event::GameChanged(g) if self.game != *g => self.game = g.clone(),
            Event::ModesChanged(m) if self.modes != *m => self.modes = m.clone(),
            Event::SharingChanged(s) if self.sharing != *s => self.sharing = s.clone(),
            Event::RolesChanged(r) if self.roles != *r => self.roles = r.clone(),
            Event::HistoryChanged(_) => self.history_rev += 1,
            Event::ShareHold(b) if self.share_hold != *b => self.share_hold = *b,
            Event::ConfigError(e) if self.config_error != *e => self.config_error = e.clone(),
            Event::ConfigWarnings(w) if self.config_warnings != *w => {
                self.config_warnings = w.clone()
            }
            Event::Slice(s) if self.parts.get(s.key()) != Some(s.json()) => {
                self.parts.insert(s.key(), s.json().clone());
            }
            Event::Defaults(d) => {
                let before = self.parts.len();
                for s in d {
                    self.parts
                        .entry(s.key())
                        .or_insert_with(|| s.json().clone());
                }
                return self.parts.len() != before;
            }
            _ => return false,
        }
        true
    }

    /// The part under `key`, if any feature published it.
    pub fn part(&self, key: &str) -> Option<&serde_json::Value> {
        self.parts.get(key).map(|v| &**v)
    }
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(tag = "type", rename_all = "lowercase")]
// State is the common message; boxing it would only add noise for callers.
#[allow(clippy::large_enum_variant)]
pub enum ServerMsg {
    Hello {
        version: u32,
    },
    State(State),
    Error {
        message: String,
    },
    History {
        items: Vec<Notif>,
        serving: bool,
    },
    Launcher(LauncherInfo),
    /// Reply to `calc`: `value` when `expr` is arithmetic, `error`
    /// only when forced. Neither: not arithmetic, no row.
    Calc {
        expr: String,
        value: Option<String>,
        error: Option<String>,
    },
    /// Reply to `launcher_tap`: a SUPER tap counted, toggle the launcher.
    #[serde(rename = "launcher_toggle")]
    LauncherToggle,
    Wallpapers(WallpaperList),
    Weather(WeatherForecast),
    /// Reply to `own_capture`: the daemon has noted the capture.
    #[serde(rename = "own_capture_ok")]
    OwnCaptureOk,
    /// Reply to `keyring_wake`: the keyring daemon answered, or there is
    /// none, or it took too long (the lock runs PAM either way).
    #[serde(rename = "keyring_ready")]
    KeyringReady,
    /// Reply to `keyring_check`: the login keyring is locked (`true`),
    /// unlocked, or not known (`null`: no Secret Service, no answer).
    #[serde(rename = "keyring_state")]
    KeyringState {
        locked: Option<bool>,
    },
    /// The open windows, classified.
    #[serde(rename = "game_windows")]
    GameWindows(GameWindows),
    /// Marked and unmarked classes; also the reply to `game_mark`,
    /// `game_unmark` and `game_reset`.
    #[serde(rename = "game_marks")]
    GameMarks(GameMarks),
    #[serde(rename = "game_status")]
    GameStatus {
        game: Option<GameSeen>,
    },
    #[serde(rename = "game_why")]
    GameWhy(GameExplain),
    /// Reply to `rules_explain` (127): the modes, the settings and who sets
    /// them, the last rule firings.
    #[serde(rename = "rules")]
    Rules(Arc<serde_json::Value>),
    /// Reply to `privacy_override` (130): `{ ok, error, share_privacy }`.
    #[serde(rename = "privacy")]
    Privacy(Arc<serde_json::Value>),
    /// A QML plugin's `run` or `stream` output (184), to the asking client.
    #[serde(rename = "plugin_out")]
    PluginOut(crate::model::PluginOut),
}

#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(tag = "type", rename_all = "lowercase")]
pub enum ClientMsg {
    Mode {
        mode: Mode,
        setting: Manual,
    },
    Dismiss {
        id: u32,
    },
    Delete {
        id: u32,
    },
    Invoke {
        id: u32,
        action: String,
    },
    /// An inline reply typed in a notification's card (`inline-reply`):
    /// sent to the app as `NotificationReplied`, never logged or stored.
    Reply {
        id: u32,
        text: ReplyText,
    },
    /// Hold a popup on screen (`on`) while its reply field is open; off
    /// gives it its timeout again.
    #[serde(rename = "popup_hold")]
    PopupHold {
        id: u32,
        on: bool,
    },
    /// A click on a notification: default action, focus, close.
    /// `classes`: the app's window classes as the shell knows them;
    /// `token`: an xdg activation token for the app, if the shell has one.
    Activate {
        id: u32,
        #[serde(default)]
        classes: Vec<String>,
        #[serde(default)]
        token: Option<String>,
    },
    /// Focus an app's window (the media widget's "Playing in" row for
    /// another player), as a notification click does: by
    /// `pid` (the player's D-Bus connection), else `classes`. Switches to
    /// its workspace.
    #[serde(rename = "focus_app")]
    FocusApp {
        #[serde(default)]
        pid: Option<u32>,
        #[serde(default)]
        classes: Vec<String>,
    },
    History,
    Clear,
    /// Do not disturb on, off or toggled.
    Dnd {
        set: DndChange,
    },
    Launched {
        app: String,
    },
    Launcher,
    /// Run a launcher command of kind `run`.
    #[serde(rename = "launcher_run")]
    LauncherRun {
        id: String,
    },
    /// Evaluate the launcher's search as arithmetic; `force`: the
    /// user typed "=", so an error is answered too.
    Calc {
        expr: String,
        #[serde(default)]
        force: bool,
    },
    /// A SUPER tap event; `fullscreen`: the focused monitor shows a
    /// fullscreen window. Answered with `launcher_toggle` when the tap counts.
    #[serde(rename = "launcher_tap")]
    LauncherTap {
        event: TapEvent,
        #[serde(default)]
        fullscreen: bool,
    },
    Wallpapers,
    Wallpaper {
        path: String,
        monitor: Option<String>,
    },
    #[serde(rename = "wallpaper_random")]
    WallpaperRandom,
    /// The wallpaper for a mode (null: back to the config's).
    #[serde(rename = "wallpaper_mode")]
    WallpaperMode {
        mode: Mode,
        path: Option<String>,
    },
    /// Mark a folder (relative to the wallpaper dir) private or not.
    #[serde(rename = "wallpaper_private")]
    WallpaperPrivate {
        folder: String,
        on: bool,
    },
    /// Show a desktop widget on this monitor from now on (null: back to
    /// its config key).
    #[serde(rename = "widget_monitor")]
    WidgetMonitor {
        widget: String,
        monitor: Option<String>,
    },
    /// Forget a remembered dock layout (166 DK2): its name or key, or
    /// `"all"`.
    #[serde(rename = "layout_forget")]
    LayoutForget {
        layout: String,
    },
    /// Display settings (182, docs/protocol.md): try a layout live.
    #[serde(rename = "displays_apply")]
    DisplaysApply {
        outputs: Vec<OutputSetting>,
    },
    /// Try `extend`, `mirror` or `only` (`output` on).
    #[serde(rename = "displays_preset")]
    DisplaysPreset {
        preset: String,
        #[serde(default)]
        output: Option<String>,
    },
    #[serde(rename = "displays_keep")]
    DisplaysKeep,
    #[serde(rename = "displays_revert")]
    DisplaysRevert,
    #[serde(rename = "displays_identify")]
    DisplaysIdentify,
    /// This set's main monitor; null: `[monitors] main`.
    #[serde(rename = "displays_main")]
    DisplaysMain {
        output: Option<String>,
    },
    #[serde(rename = "displays_forget")]
    DisplaysForget {
        profile: String,
    },
    /// Snap `moved`; answered in the part's `snapped`.
    #[serde(rename = "displays_snap")]
    DisplaysSnap {
        seq: u64,
        outputs: Vec<OutputSetting>,
        moved: String,
    },
    /// The picker's live preview: `path` null when it ends.
    #[serde(rename = "wallpaper_preview")]
    WallpaperPreview {
        path: Option<String>,
        #[serde(default)]
        monitor: Option<String>,
    },
    /// The picker previews a whole wallpaper set (128): `paths` is
    /// connector -> picture; `name` null (and `paths` empty) when it ends.
    #[serde(rename = "wallpaper_preview_set")]
    WallpaperPreviewSet {
        name: Option<String>,
        #[serde(default)]
        paths: BTreeMap<String, String>,
    },
    /// Wallpaper sets (128): apply, save, delete or step through them.
    #[serde(rename = "wallpaper_sets")]
    WallpaperSets {
        op: SetOp,
        #[serde(default)]
        name: Option<String>,
        /// `save`: which picture drives the colours (a monitor selector or
        /// "all"); null: `[theme]` decides.
        #[serde(default)]
        seed: Option<String>,
    },
    Weather,
    #[serde(rename = "screenshot_taken")]
    ScreenshotTaken {
        file: String,
    },
    #[serde(rename = "screenshot_monitor")]
    ScreenshotMonitor,
    /// A screenshot of this monitor (the game overlay's button).
    #[serde(rename = "screenshot_of")]
    ScreenshotOf {
        monitor: String,
    },
    /// Save the clip buffer.
    #[serde(rename = "clip_save")]
    ClipSave,
    Record {
        region: bool,
        sound: bool,
        clipboard: bool,
    },
    #[serde(rename = "record_pause")]
    RecordPause,
    /// spectra itself is about to copy these monitors and windows
    /// (addresses); the reply is `own_capture_ok`.
    #[serde(rename = "own_capture")]
    OwnCapture {
        monitors: Vec<String>,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        windows: Vec<String>,
    },
    Lock,
    Locked {
        locked: bool,
    },
    #[serde(rename = "lock_failed")]
    LockFailed,
    /// The lock screen is about to run PAM: wake the keyring daemon so
    /// pam_gnome_keyring can unlock it; the reply is `keyring_ready`.
    #[serde(rename = "keyring_wake")]
    KeyringWake,
    /// The lock screen asks whether the login keyring is locked (a finger
    /// can't unlock it).
    /// Read-only; the reply is `keyring_state`.
    #[serde(rename = "keyring_check")]
    KeyringCheck,
    Brightness {
        monitor: Option<String>,
        value: Option<u8>,
        step: Option<i32>,
    },
    /// Settings › Fingerprints (171, 178): `finger` is one of fprintd's ten
    /// names (`enroll`, `delete`, `open`).
    Fingerprint {
        op: FingerprintOp,
        #[serde(default)]
        finger: Option<String>,
    },
    Idle {
        stage: IdleStage,
        idle: bool,
    },
    /// Switch the power profile (power-profiles-daemon's name).
    #[serde(rename = "power_profile")]
    PowerProfile {
        profile: String,
    },
    /// A brightness key on the focused monitor `focused`; the daemon's
    /// `[brightness] keys` picks the screens it changes.
    #[serde(rename = "brightness_key")]
    BrightnessKey {
        focused: Option<String>,
        step: i32,
    },
    /// The keyboard backlight: exactly one of `value` (a level) or `step`.
    #[serde(rename = "kbd_brightness")]
    KbdBrightness {
        value: Option<u8>,
        step: Option<i32>,
    },
    /// Airplane mode on, off or (`on` missing) toggled: rfkill blocks or
    /// unblocks every radio.
    Airplane {
        #[serde(default)]
        on: Option<bool>,
    },
    /// Lift (or set) one radio's soft block, `radio` "wifi" or
    /// "bluetooth"; airplane mode stays as it is.
    #[serde(rename = "radio_block")]
    RadioBlock {
        radio: String,
        blocked: bool,
    },
    /// Pair a Bluetooth device (its BlueZ object path) through Spectra's agent.
    #[serde(rename = "bluetooth_pair")]
    BluetoothPair {
        device: String,
    },
    /// The answer to the pairing's question (`false` also cancels it).
    #[serde(rename = "bluetooth_pair_reply")]
    BluetoothPairReply {
        accept: bool,
    },
    /// Ask the connect app (170, 175): `device` an id or name (empty: the
    /// first paired one in reach in `[connect] devices`), `arg` the file or
    /// link to share, the command to run, or the window's page (`open`).
    Connect {
        op: crate::model::ConnectOp,
        #[serde(default)]
        device: String,
        #[serde(default)]
        arg: String,
    },
    #[serde(rename = "game_windows")]
    GameWindows,
    #[serde(rename = "game_marks")]
    GameMarks,
    #[serde(rename = "game_status")]
    GameStatus,
    #[serde(rename = "game_why")]
    GameWhy {
        class: String,
    },
    #[serde(rename = "game_mark")]
    GameMark {
        classes: Vec<String>,
    },
    #[serde(rename = "game_unmark")]
    GameUnmark {
        classes: Vec<String>,
    },
    #[serde(rename = "game_reset")]
    GameReset {
        classes: Vec<String>,
    },
    /// Why the modes and settings are as they are (127).
    #[serde(rename = "rules_explain")]
    RulesExplain,
    /// The welcome (173); `skipped`: the steps left on `done`/`skip`.
    Welcome {
        op: crate::model::WelcomeOp,
        #[serde(default)]
        skipped: Vec<String>,
    },
    /// Open the settings window (178) at `page` (one of `SETTINGS_PAGES`;
    /// none: where it was).
    Settings {
        #[serde(default)]
        page: Option<String>,
    },
    /// What a share hides, for this share only (130): `status` asks,
    /// `show`/`hide` change the named items (`all`: every live one),
    /// `reset` goes back to config. `source`: card, key or cli.
    #[serde(rename = "privacy_override")]
    PrivacyOverride {
        op: PrivacyOp,
        #[serde(default)]
        items: Vec<String>,
        #[serde(default)]
        source: Option<String>,
    },
    /// The Nextcloud app (174): `sign_in` opens its window, where the
    /// sign-in starts on the user's press (the welcome's step).
    Nextcloud {
        op: NextcloudOp,
    },
    /// Act on a plugin (184): a click on a command module, its menu (`row`
    /// for `pick`), a restart, its log; a QML plugin's reports (`slot`,
    /// `text`) and calls (`id`, `argv`, `text` for `log_line`).
    Plugin {
        op: crate::model::PluginOp,
        name: String,
        #[serde(default)]
        row: Option<usize>,
        #[serde(default)]
        slot: Option<String>,
        #[serde(default)]
        text: Option<String>,
        #[serde(default)]
        id: Option<u64>,
        #[serde(default)]
        argv: Vec<String>,
    },
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::bus::Event;
    use crate::model::{
        BarInfo, Exposure, Fit, Game, IdleStage, LauncherInfo, Manual, Mode, Snapshot, Stats,
        WallpaperItem, WallpaperList, WallpaperView,
    };
    use crate::slice::Slice;

    #[test]
    fn plugin_messages_parse() {
        use crate::model::PluginOp;
        let p = |s: &str| serde_json::from_str::<ClientMsg>(s).unwrap();
        let op = |m: ClientMsg| match m {
            ClientMsg::Plugin {
                op,
                name,
                row,
                slot,
                text,
                id,
                argv,
            } => (op, name, row, slot, text, id, argv),
            _ => panic!("not a plugin message"),
        };
        assert_eq!(
            op(p(r#"{"type":"plugin","op":"right_click","name":"vpn"}"#)),
            (
                PluginOp::RightClick,
                "vpn".into(),
                None,
                None,
                None,
                None,
                vec![]
            )
        );
        assert_eq!(
            op(p(r#"{"type":"plugin","op":"pick","name":"vpn","row":2}"#)).2,
            Some(2)
        );
        assert_eq!(
            op(p(
                r#"{"type":"plugin","op":"failed","name":"ws","slot":"bar","text":"Bar.qml:3: syntax error"}"#
            )),
            (
                PluginOp::Failed,
                "ws".into(),
                None,
                Some("bar".into()),
                Some("Bar.qml:3: syntax error".into()),
                None,
                vec![]
            )
        );
        let s = op(p(
            r#"{"type":"plugin","op":"stream","name":"ws","id":7,"argv":["nmcli","-t"]}"#,
        ));
        assert_eq!((s.0, s.5, s.6.len()), (PluginOp::Stream, Some(7), 2));
        let out = serde_json::to_value(ServerMsg::PluginOut(crate::model::PluginOut {
            name: "ws".into(),
            id: 7,
            lines: vec!["a".into()],
            ..Default::default()
        }))
        .unwrap();
        assert_eq!(out["type"], "plugin_out");
        assert_eq!(out["lines"][0], "a");
    }

    #[test]
    fn laptop_radio_messages_parse() {
        let p = |s: &str| serde_json::from_str::<ClientMsg>(s).unwrap();
        assert_eq!(
            p(r#"{"type":"airplane"}"#),
            ClientMsg::Airplane { on: None }
        );
        assert_eq!(
            p(r#"{"type":"airplane","on":true}"#),
            ClientMsg::Airplane { on: Some(true) }
        );
        assert_eq!(
            p(r#"{"type":"radio_block","radio":"wifi","blocked":false}"#),
            ClientMsg::RadioBlock {
                radio: "wifi".into(),
                blocked: false
            }
        );
        assert_eq!(
            p(r#"{"type":"bluetooth_pair","device":"/org/bluez/hci0/dev_X"}"#),
            ClientMsg::BluetoothPair {
                device: "/org/bluez/hci0/dev_X".into()
            }
        );
        assert_eq!(
            p(r#"{"type":"bluetooth_pair_reply","accept":false}"#),
            ClientMsg::BluetoothPairReply { accept: false }
        );
        assert_eq!(
            p(r#"{"type":"brightness_key","focused":"eDP-1","step":-1}"#),
            ClientMsg::BrightnessKey {
                focused: Some("eDP-1".into()),
                step: -1
            }
        );
        assert_eq!(
            p(r#"{"type":"kbd_brightness","step":1}"#),
            ClientMsg::KbdBrightness {
                value: None,
                step: Some(1)
            }
        );
    }
    fn game() -> Game {
        Game {
            class: "steam_app_1".into(),
            monitor: "DP-1".into(),
        }
    }

    #[test]
    fn connect_messages_parse() {
        use crate::model::ConnectOp;
        let p = |s: &str| serde_json::from_str::<ClientMsg>(s).unwrap();
        assert_eq!(
            p(r#"{"type":"connect","op":"ring"}"#),
            ClientMsg::Connect {
                op: ConnectOp::Ring,
                device: String::new(),
                arg: String::new()
            }
        );
        assert_eq!(
            p(r#"{"type":"connect","op":"run","device":"p1","arg":"silence"}"#),
            ClientMsg::Connect {
                op: ConnectOp::Run,
                device: "p1".into(),
                arg: "silence".into()
            }
        );
        assert!(serde_json::from_str::<ClientMsg>(r#"{"type":"connect","op":"sms"}"#).is_err());
    }

    #[test]
    fn hello_json() {
        let s = serde_json::to_string(&ServerMsg::Hello { version: 1 }).unwrap();
        assert_eq!(s, r#"{"type":"hello","version":1}"#);
    }

    #[test]
    fn state_json() {
        let mut state = State {
            modes: vec![Mode::Gaming],
            game: Some(game()),
            ..State::default()
        };
        state.apply(&Event::Slice(Slice::new(BarInfo::default())));
        let s = serde_json::to_string(&ServerMsg::State(state)).unwrap();
        assert!(
            s.starts_with(r#"{"type":"state","modes":["gaming"],"game":{"class":"steam_app_1","monitor":"DP-1"},"sharing":null,"roles":{"main":null,"#),
            "{s}"
        );
        assert!(
            s.contains(r#""config_error":null,"config_warnings":[],"bar":{"default":{"#),
            "{s}"
        );
    }

    #[test]
    fn state_json_with_sharing() {
        let state = State {
            modes: vec![Mode::Sharing],
            sharing: Some(crate::model::Sharing {
                monitors: vec!["DP-1".into()],
                window: false,
                indicator: Some("DP-3".into()),
                ..Default::default()
            }),
            ..State::default()
        };
        let s = serde_json::to_string(&ServerMsg::State(state)).unwrap();
        assert_eq!(
            s,
            r##"{"type":"state","modes":["sharing"],"game":null,"sharing":{"monitors":["DP-1"],"window":false,"indicator":"DP-3","full":[],"regions":[],"workspaces":[],"windows":[],"window_looks":{}},"roles":{"main":null,"comms":null,"media":null,"secondary":null,"left_of_main":null,"right_of_main":null,"leftmost":null,"rightmost":null,"widgets":{},"widget_menu":false},"history_rev":0,"share_hold":false,"config_error":null,"config_warnings":[]}"##
        );
    }

    #[test]
    fn apply_roles_changed() {
        let mut st = State::default();
        let e = Event::RolesChanged(Roles {
            main: Some("DP-1".into()),
            ..Roles::default()
        });
        assert!(st.apply(&e));
        assert!(!st.apply(&e));
    }

    #[test]
    fn apply_slice_and_defaults() {
        let mut st = State::default();
        let mut info = BarInfo::default();
        info.default.enable = false;
        let e = Event::Slice(Slice::new(info));
        assert!(st.apply(&e));
        assert!(!st.apply(&e));
        assert_eq!(st.part("bar").unwrap()["default"]["enable"], false);
        // A default never replaces a part already published.
        let d = Event::Defaults(vec![
            Slice::default_of::<BarInfo>(),
            Slice::default_of::<Option<Stats>>(),
        ]);
        assert!(st.apply(&d));
        assert!(!st.apply(&d));
        assert_eq!(st.part("bar").unwrap()["default"]["enable"], false);
        assert_eq!(st.part("stats"), Some(&serde_json::Value::Null));
    }

    #[test]
    fn state_serializes_bar_workspaces_look() {
        use crate::model::WorkspacesLook;
        let mut info = BarInfo::default();
        info.default.workspaces.look = WorkspacesLook::NumbersMerged;
        let mut m = info.default.clone();
        m.workspaces.look = WorkspacesLook::DotsMerged;
        info.monitors.insert("DP-1".into(), m);
        let v = serde_json::to_value(&info).unwrap();
        assert_eq!(v["default"]["workspaces"]["look"], "numbers-merged");
        assert_eq!(v["monitors"]["DP-1"]["workspaces"]["look"], "dots-merged");
    }

    #[test]
    fn state_serializes_bar_workspaces_special() {
        use crate::model::{SpecialPlace, SpecialShow, SpecialWhen};
        let mut info = BarInfo::default();
        let s = &mut info.default.workspaces.special;
        s.place = SpecialPlace::Swap;
        s.show = SpecialShow::Open;
        s.when = SpecialWhen::Always;
        s.name = true;
        s.icons.insert("magic".into(), "auto_awesome".into());
        let v = serde_json::to_value(&info).unwrap();
        assert_eq!(
            v["default"]["workspaces"]["special"],
            serde_json::json!({"place": "swap", "show": "open", "when": "always", "name": true, "windows": false, "icons": {"magic": "auto_awesome"}})
        );
    }

    #[test]
    fn state_serializes_bar_tray_look() {
        use crate::model::{TrayLook, TrayMenuIcons, TraySubmenu, TrayTint};
        let mut info = BarInfo::default();
        info.default.tray.look = TrayLook::Divider;
        info.default.tray.submenu = TraySubmenu::Inline;
        info.default.tray.menu_icons = TrayMenuIcons::Tint;
        info.default.tray.recolour = false;
        info.default.tray.tint = TrayTint::Shade;
        info.default.tray.tint_strength = 0.5;
        info.monitors.insert("DP-1".into(), info.default.clone());
        let v = serde_json::to_value(&info).unwrap();
        assert_eq!(v["default"]["tray"]["look"], "divider");
        assert_eq!(v["default"]["tray"]["submenu"], "inline");
        assert_eq!(v["default"]["tray"]["menu_icons"], "tint");
        assert_eq!(v["default"]["tray"]["recolour"], false);
        assert_eq!(v["default"]["tray"]["tint"], "shade");
        assert_eq!(v["default"]["tray"]["tint_strength"], 0.5);
        assert_eq!(v["monitors"]["DP-1"]["tray"]["look"], "divider");
    }

    #[test]
    fn state_serializes_bar_audio() {
        use crate::model::{AudioIcon, AudioLook};
        let mut info = BarInfo::default();
        info.default.audio.look = AudioLook::Outputs;
        info.default
            .audio
            .icons
            .insert("hdmi".into(), AudioIcon::Tv);
        info.default
            .audio
            .icons
            .insert("buds".into(), AudioIcon::Headphones);
        info.default.audio.skip = vec!["dp".into()];
        let mut m = info.default.clone();
        m.audio.look = AudioLook::Volume;
        info.monitors.insert("DP-1".into(), m);
        let v = serde_json::to_value(&info).unwrap();
        assert_eq!(v["default"]["audio"]["look"], "outputs");
        assert_eq!(
            v["default"]["audio"]["icons"],
            serde_json::json!({"buds": "headphones", "hdmi": "tv"})
        );
        assert_eq!(v["default"]["audio"]["skip"], serde_json::json!(["dp"]));
        assert_eq!(v["monitors"]["DP-1"]["audio"]["look"], "volume");
        for (l, s) in [
            (AudioLook::Output, "output"),
            (AudioLook::Ring, "ring"),
            (AudioLook::Outputs, "outputs"),
            (AudioLook::Bar, "bar"),
            (AudioLook::Volume, "volume"),
        ] {
            assert_eq!(serde_json::to_value(l).unwrap(), s);
        }
        assert_eq!(serde_json::to_value(AudioIcon::Speaker).unwrap(), "speaker");
        let mut info = BarInfo::default();
        info.default.audio.click = crate::model::AudioClick::None;
        info.default.audio.scroll = crate::model::AudioScroll::Output;
        info.default.audio.popout.open = crate::model::AudioPopoutOpen::Click;
        info.default.audio.popout.sections = vec![crate::model::AudioSection::Mic];
        let v = serde_json::to_value(&info).unwrap();
        assert_eq!(v["default"]["audio"]["click"], "none");
        assert_eq!(v["default"]["audio"]["scroll"], "output");
        assert_eq!(v["default"]["audio"]["popout"]["open"], "click");
        assert_eq!(
            v["default"]["audio"]["popout"]["sections"],
            serde_json::json!(["mic"])
        );
    }

    #[test]
    fn game_client_msgs_parse() {
        let p = |s: &str| serde_json::from_str::<ClientMsg>(s).unwrap();
        assert_eq!(p(r#"{"type":"game_windows"}"#), ClientMsg::GameWindows);
        assert_eq!(p(r#"{"type":"game_marks"}"#), ClientMsg::GameMarks);
        assert_eq!(p(r#"{"type":"game_status"}"#), ClientMsg::GameStatus);
        assert_eq!(
            p(r#"{"type":"game_why","class":"x"}"#),
            ClientMsg::GameWhy { class: "x".into() }
        );
        assert_eq!(
            p(r#"{"type":"game_mark","classes":["a","b"]}"#),
            ClientMsg::GameMark {
                classes: vec!["a".into(), "b".into()]
            }
        );
        assert_eq!(
            p(r#"{"type":"game_unmark","classes":[]}"#),
            ClientMsg::GameUnmark { classes: vec![] }
        );
        assert_eq!(
            p(r#"{"type":"game_reset","classes":["a"]}"#),
            ClientMsg::GameReset {
                classes: vec!["a".into()]
            }
        );
    }

    #[test]
    fn game_server_msgs_json() {
        use crate::model::{GameStep, GameWhy, GameWindow};
        let w = ServerMsg::GameWindows(GameWindows {
            windows: vec![GameWindow {
                number: 1,
                app: "Vintage Story".into(),
                class: "Vintagestory".into(),
                monitor: "DP-1".into(),
                game: true,
                why: GameWhy::Desktop,
                on_screen: true,
            }],
            game: Some(GameSeen {
                class: "Vintagestory".into(),
                monitor: "DP-1".into(),
                why: GameWhy::Desktop,
            }),
        });
        assert_eq!(
            serde_json::to_string(&w).unwrap(),
            r#"{"type":"game_windows","windows":[{"number":1,"app":"Vintage Story","class":"Vintagestory","monitor":"DP-1","game":true,"why":"desktop","on_screen":true}],"game":{"class":"Vintagestory","monitor":"DP-1","why":"desktop"}}"#
        );
        let m = ServerMsg::GameMarks(GameMarks {
            marked: vec!["a".into()],
            unmarked: vec![],
        });
        assert_eq!(
            serde_json::to_string(&m).unwrap(),
            r#"{"type":"game_marks","marked":["a"],"unmarked":[]}"#
        );
        assert_eq!(
            serde_json::to_string(&ServerMsg::GameStatus { game: None }).unwrap(),
            r#"{"type":"game_status","game":null}"#
        );
        let x = ServerMsg::GameWhy(GameExplain {
            class: "steam".into(),
            running: false,
            game: false,
            why: GameWhy::NotGames,
            steps: vec![GameStep {
                rule: GameWhy::NotGames,
                hit: Some(true),
                detail: "(?i)^steam$".into(),
            }],
        });
        assert_eq!(
            serde_json::to_string(&x).unwrap(),
            r#"{"type":"game_why","class":"steam","running":false,"game":false,"why":"not_games","steps":[{"rule":"not_games","hit":true,"detail":"(?i)^steam$"}]}"#
        );
    }

    #[test]
    fn client_mode_parses() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"mode","mode":"gaming","setting":"off"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Mode {
                mode: Mode::Gaming,
                setting: Manual::Off
            }
        );
    }

    fn notif(id: u32) -> crate::model::Notif {
        crate::model::Notif {
            id,
            app: "a".into(),
            summary: "s".into(),
            body: "b".into(),
            icon: String::new(),
            image: None,
            urgency: Default::default(),
            actions: vec![],
            time: 0,
            desktop_entry: None,
            origin: None,
            category: None,
            reply_placeholder: None,
        }
    }

    #[test]
    fn client_reply_parses_and_hides_its_text() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"reply","id":3,"text":"see you at 8"}"#).unwrap();
        let ClientMsg::Reply { id, text } = &m else {
            panic!("not a reply")
        };
        assert_eq!((*id, text.as_str()), (3, "see you at 8"));
        assert!(!format!("{m:?}").contains("see you"));
    }

    #[test]
    fn client_popup_hold_parses() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"popup_hold","id":3,"on":true}"#).unwrap();
        assert_eq!(m, ClientMsg::PopupHold { id: 3, on: true });
    }

    #[test]
    fn client_dismiss_parses() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"dismiss","id":3}"#).unwrap();
        assert_eq!(m, ClientMsg::Dismiss { id: 3 });
    }

    #[test]
    fn client_delete_parses() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"delete","id":3}"#).unwrap();
        assert_eq!(m, ClientMsg::Delete { id: 3 });
    }

    #[test]
    fn history_json_has_serving() {
        let s = serde_json::to_string(&ServerMsg::History {
            items: vec![],
            serving: true,
        })
        .unwrap();
        assert_eq!(s, r#"{"type":"history","items":[],"serving":true}"#);
    }

    #[test]
    fn notif_old_json_loads() {
        let n: Notif = serde_json::from_str(
            r#"{"id":1,"app":"a","summary":"s","body":"b","icon":"","image":null,"urgency":"normal","actions":[],"time":0}"#,
        )
        .unwrap();
        assert_eq!((n.desktop_entry, n.category), (None, None));
    }

    #[test]
    fn notif_json_field_order() {
        let mut n = notif(1);
        n.time = 1;
        let s = serde_json::to_string(&n).unwrap();
        assert!(
            s.ends_with(
                r#""time":1,"desktop_entry":null,"category":null,"reply_placeholder":null}"#
            ),
            "{s}"
        );
    }

    #[test]
    fn apply_history_changed_bumps_rev() {
        let mut st = State::default();
        let e = Event::HistoryChanged(std::sync::Arc::new(vec![]));
        assert!(st.apply(&e));
        assert!(st.apply(&e));
        assert_eq!(st.history_rev, 2);
    }

    #[test]
    fn notifications_info_json() {
        use crate::model::{
            HistoryActions, HistoryInfo, HistoryLook, HistoryPlace, NotificationsInfo,
        };
        let info = NotificationsInfo {
            history: HistoryInfo {
                look: HistoryLook::Timeline,
                place: HistoryPlace::Float,
                actions: HistoryActions::Hover,
                split_by_image: vec!["firefox".into()],
                no_split: vec!["zen".into()],
                keep_clicked: false,
                keep_dismissed: false,
            },
            dnd: true,
            reply: true,
        };
        let s = serde_json::to_value(&info).unwrap();
        assert_eq!(
            s,
            serde_json::json!({"history":{"look":"timeline","place":"float","actions":"hover","split_by_image":["firefox"],"no_split":["zen"],"keep_clicked":false,"keep_dismissed":false},"dnd":true,"reply":true})
        );
    }

    #[test]
    fn client_dnd_parses() {
        use crate::model::DndChange;
        for (j, want) in [
            ("on", DndChange::On),
            ("off", DndChange::Off),
            ("toggle", DndChange::Toggle),
        ] {
            let m: ClientMsg =
                serde_json::from_str(&format!(r#"{{"type":"dnd","set":"{j}"}}"#)).unwrap();
            assert_eq!(m, ClientMsg::Dnd { set: want });
        }
        assert!(serde_json::from_str::<ClientMsg>(r#"{"type":"dnd","set":"maybe"}"#).is_err());
    }

    #[test]
    fn dnd_change_applies() {
        use crate::model::DndChange;
        assert!(DndChange::On.apply(false));
        assert!(!DndChange::Off.apply(true));
        assert!(DndChange::Toggle.apply(false));
        assert!(!DndChange::Toggle.apply(true));
    }

    #[test]
    fn apply_share_hold() {
        let mut st = State::default();
        assert!(st.apply(&Event::ShareHold(true)));
        assert!(st.share_hold);
        assert!(!st.apply(&Event::ShareHold(true)));
        assert!(st.apply(&Event::ShareHold(false)));
        assert!(!st.share_hold);
    }

    #[test]
    fn client_invoke_parses() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"invoke","id":3,"action":"open"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Invoke {
                id: 3,
                action: "open".into()
            }
        );
    }

    #[test]
    fn client_activate_parses() {
        let m: ClientMsg = serde_json::from_str(
            r#"{"type":"activate","id":3,"classes":["teams-for-linux"],"token":"t1"}"#,
        )
        .unwrap();
        assert_eq!(
            m,
            ClientMsg::Activate {
                id: 3,
                classes: vec!["teams-for-linux".into()],
                token: Some("t1".into())
            }
        );
        let m: ClientMsg = serde_json::from_str(r#"{"type":"activate","id":4}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Activate {
                id: 4,
                classes: vec![],
                token: None
            }
        );
    }

    #[test]
    fn client_focus_app_parses() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"focus_app","pid":4242,"classes":["zen"]}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::FocusApp {
                pid: Some(4242),
                classes: vec!["zen".into()]
            }
        );
        let m: ClientMsg = serde_json::from_str(r#"{"type":"focus_app"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::FocusApp {
                pid: None,
                classes: vec![]
            }
        );
    }

    #[test]
    fn client_history_parses() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"history"}"#).unwrap();
        assert_eq!(m, ClientMsg::History);
    }

    #[test]
    fn client_clear_parses() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"clear"}"#).unwrap();
        assert_eq!(m, ClientMsg::Clear);
    }

    #[test]
    fn launched_parses() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"launched","app":"firefox"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Launched {
                app: "firefox".into()
            }
        );
    }

    #[test]
    fn launcher_request_parses() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"launcher"}"#).unwrap();
        assert_eq!(m, ClientMsg::Launcher);
    }

    #[test]
    fn launcher_reply_shape() {
        let s = serde_json::to_string(&ServerMsg::Launcher(LauncherInfo {
            counts: [("a".to_string(), 2)].into(),
            hidden: vec!["x".into()],
            terminal: vec!["kitty".into()],
            look: crate::model::LauncherLook::Filled,
            position: crate::model::LauncherPosition::Corner,
            favourites: vec!["firefox".into()],
            prefix: ">".into(),
            commands: vec![crate::model::LauncherCommand {
                id: "power.shutdown".into(),
                name: "Shut down".into(),
                description: "Power off".into(),
                icon: "power_settings_new".into(),
                kind: crate::model::LauncherCommandKind::Run,
                guarded: true,
                section: "power".into(),
                keywords: vec!["poweroff".into()],
            }],
            countdown_s: 5,
            super_tap: Default::default(),
        }))
        .unwrap();
        assert_eq!(
            s,
            r#"{"type":"launcher","counts":{"a":2},"hidden":["x"],"terminal":["kitty"],"look":"filled","position":"corner","favourites":["firefox"],"prefix":">","commands":[{"id":"power.shutdown","name":"Shut down","description":"Power off","icon":"power_settings_new","kind":"run","guarded":true,"section":"power","keywords":["poweroff"]}],"countdown_s":5,"super_tap":{"when":"not_fullscreen","hold_ms":400}}"#
        );
        let d = serde_json::to_string(&ServerMsg::Launcher(LauncherInfo::default())).unwrap();
        assert_eq!(
            d,
            r#"{"type":"launcher","counts":{},"hidden":[],"terminal":["kitty"],"look":"tint","position":"bottom","favourites":[],"prefix":">","commands":[],"countdown_s":5,"super_tap":{"when":"not_fullscreen","hold_ms":400}}"#
        );
    }

    #[test]
    fn launcher_tap_shapes() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"launcher_tap","event":"up","fullscreen":true}"#)
                .unwrap();
        assert_eq!(
            m,
            ClientMsg::LauncherTap {
                event: TapEvent::Up,
                fullscreen: true
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"launcher_tap","event":"interrupt"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::LauncherTap {
                event: TapEvent::Interrupt,
                fullscreen: false
            }
        );
        assert_eq!(
            serde_json::to_string(&ServerMsg::LauncherToggle).unwrap(),
            r#"{"type":"launcher_toggle"}"#
        );
    }

    #[test]
    fn launcher_run_and_calc_parse() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"launcher_run","id":"power.suspend"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::LauncherRun {
                id: "power.suspend".into()
            }
        );
        let m: ClientMsg = serde_json::from_str(r#"{"type":"calc","expr":"1+1"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Calc {
                expr: "1+1".into(),
                force: false
            }
        );
        let s = serde_json::to_string(&ServerMsg::Calc {
            expr: "1+1".into(),
            value: Some("2".into()),
            error: None,
        })
        .unwrap();
        assert_eq!(
            s,
            r#"{"type":"calc","expr":"1+1","value":"2","error":null}"#
        );
    }

    #[test]
    fn launcher_events_leave_state_alone() {
        let mut st = State::default();
        assert!(!st.apply(&Event::Client(ClientMsg::Launched { app: "a".into() })));
        assert!(!st.apply(&Event::LauncherChanged(Default::default())));
    }

    #[test]
    fn history_reply_json() {
        let mut n = notif(1);
        n.body = "b".into();
        let s = serde_json::to_string(&ServerMsg::History {
            items: vec![n],
            serving: false,
        })
        .unwrap();
        assert_eq!(
            s,
            r#"{"type":"history","items":[{"id":1,"app":"a","summary":"s","body":"b","icon":"","image":null,"urgency":"normal","actions":[],"time":0,"desktop_entry":null,"category":null,"reply_placeholder":null}],"serving":false}"#
        );
    }

    #[test]
    fn wallpaper_set_msgs_parse() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"wallpaper_sets","op":"apply","name":"Fog"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::WallpaperSets {
                op: SetOp::Apply,
                name: Some("Fog".into()),
                seed: None
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"wallpaper_sets","op":"next"}"#).unwrap();
        assert!(matches!(
            m,
            ClientMsg::WallpaperSets {
                op: SetOp::Next,
                ..
            }
        ));
        let m: ClientMsg = serde_json::from_str(
            r#"{"type":"wallpaper_preview_set","name":"Fog","paths":{"DP-1":"/a.jpg"}}"#,
        )
        .unwrap();
        assert_eq!(
            m,
            ClientMsg::WallpaperPreviewSet {
                name: Some("Fog".into()),
                paths: [("DP-1".to_string(), "/a.jpg".to_string())].into()
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"wallpaper_preview_set","name":null}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::WallpaperPreviewSet {
                name: None,
                paths: BTreeMap::new()
            }
        );
    }

    #[test]
    fn wallpaper_client_msgs_parse() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"wallpapers"}"#).unwrap();
        assert_eq!(m, ClientMsg::Wallpapers);
        let m: ClientMsg = serde_json::from_str(
            r#"{"type":"wallpaper_preview","path":"/w/a.jpg","monitor":"DP-2"}"#,
        )
        .unwrap();
        assert_eq!(
            m,
            ClientMsg::WallpaperPreview {
                path: Some("/w/a.jpg".into()),
                monitor: Some("DP-2".into())
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"wallpaper_preview","path":null}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::WallpaperPreview {
                path: None,
                monitor: None
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"wallpaper","path":"/w/a.jpg","monitor":null}"#)
                .unwrap();
        assert_eq!(
            m,
            ClientMsg::Wallpaper {
                path: "/w/a.jpg".into(),
                monitor: None
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"wallpaper","path":"/w/a.jpg","monitor":"comms"}"#)
                .unwrap();
        assert_eq!(
            m,
            ClientMsg::Wallpaper {
                path: "/w/a.jpg".into(),
                monitor: Some("comms".into())
            }
        );
        let m: ClientMsg = serde_json::from_str(r#"{"type":"wallpaper_random"}"#).unwrap();
        assert_eq!(m, ClientMsg::WallpaperRandom);
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"wallpaper_mode","mode":"sharing","path":null}"#)
                .unwrap();
        assert_eq!(
            m,
            ClientMsg::WallpaperMode {
                mode: Mode::Sharing,
                path: None
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"wallpaper_private","folder":"nsfw","on":true}"#)
                .unwrap();
        assert_eq!(
            m,
            ClientMsg::WallpaperPrivate {
                folder: "nsfw".into(),
                on: true
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"widget_monitor","widget":"media","monitor":"DP-2"}"#)
                .unwrap();
        assert_eq!(
            m,
            ClientMsg::WidgetMonitor {
                widget: "media".into(),
                monitor: Some("DP-2".into())
            }
        );
    }

    #[test]
    fn wallpapers_reply_shape() {
        let s = serde_json::to_string(&ServerMsg::Wallpapers(WallpaperList {
            dir: "/w".into(),
            items: vec![WallpaperItem {
                path: "/w/a.jpg".into(),
                rel: "a.jpg".into(),
                private: false,
                thumb: None,
            }],
            ..Default::default()
        }))
        .unwrap();
        assert_eq!(
            s,
            r#"{"type":"wallpapers","dir":"/w","items":[{"path":"/w/a.jpg","rel":"a.jpg","private":false}],"modes":{},"private":[],"private_config":[],"choices":false,"sets":[],"set":null}"#
        );
    }

    #[test]
    fn wallpaper_view_json() {
        let v = WallpaperView {
            path: None,
            fit: Fit::Cover,
        };
        assert_eq!(
            serde_json::to_string(&v).unwrap(),
            r#"{"path":null,"fit":"cover"}"#
        );
    }

    #[test]
    fn wallpaper_events_leave_state_alone() {
        let mut st = State::default();
        assert!(!st.apply(&Event::ShareExposure(Exposure::default())));
        assert!(!st.apply(&Event::WallpaperListChanged(Default::default())));
        assert!(!st.apply(&Event::Client(ClientMsg::Wallpaper {
            path: "/w/a.jpg".into(),
            monitor: None
        })));
        assert!(!st.apply(&Event::Client(ClientMsg::WallpaperRandom)));
        assert!(!st.apply(&Event::Client(ClientMsg::Wallpapers)));
    }

    #[test]
    fn apply_reports_change() {
        let mut st = State::default();
        let e = Event::GameChanged(Some(game()));
        assert!(st.apply(&e));
        assert!(!st.apply(&e));
        let w = Event::WindowsChanged(Snapshot {
            monitors: vec![],
            windows: vec![],
        });
        assert!(!st.apply(&w));
    }

    #[test]
    fn client_msg_fingerprint() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"fingerprint","op":"enroll","finger":"right-thumb"}"#)
                .unwrap();
        assert_eq!(
            m,
            ClientMsg::Fingerprint {
                op: FingerprintOp::Enroll,
                finger: Some("right-thumb".into())
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"fingerprint","op":"delete_all"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Fingerprint {
                op: FingerprintOp::DeleteAll,
                finger: None
            }
        );
        let s = serde_json::to_value(crate::model::FingerprintEnroll::default()).unwrap();
        assert_eq!(s["reader"], "unknown");
        assert_eq!(s["enroll"], serde_json::Value::Null);
    }

    #[test]
    fn client_msg_lock_family() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"lock"}"#).unwrap();
        assert_eq!(m, ClientMsg::Lock);
        let m: ClientMsg = serde_json::from_str(r#"{"type":"locked","locked":true}"#).unwrap();
        assert_eq!(m, ClientMsg::Locked { locked: true });
        let m: ClientMsg = serde_json::from_str(r#"{"type":"lock_failed"}"#).unwrap();
        assert_eq!(m, ClientMsg::LockFailed);
        let m: ClientMsg = serde_json::from_str(r#"{"type":"keyring_wake"}"#).unwrap();
        assert_eq!(m, ClientMsg::KeyringWake);
        assert_eq!(
            serde_json::to_string(&ServerMsg::KeyringReady).unwrap(),
            r#"{"type":"keyring_ready"}"#
        );
        let m: ClientMsg = serde_json::from_str(r#"{"type":"keyring_check"}"#).unwrap();
        assert_eq!(m, ClientMsg::KeyringCheck);
        assert_eq!(
            serde_json::to_string(&ServerMsg::KeyringState { locked: None }).unwrap(),
            r#"{"type":"keyring_state","locked":null}"#
        );
        assert_eq!(
            serde_json::to_string(&ServerMsg::KeyringState { locked: Some(true) }).unwrap(),
            r#"{"type":"keyring_state","locked":true}"#
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"idle","stage":"screens_off","idle":false}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Idle {
                stage: IdleStage::ScreensOff,
                idle: false
            }
        );
        assert!(
            serde_json::from_str::<ClientMsg>(r#"{"type":"idle","stage":"nope","idle":true}"#)
                .is_err()
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"idle","stage":"dim","idle":true}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Idle {
                stage: IdleStage::Dim,
                idle: true
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"power_profile","profile":"power-saver"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::PowerProfile {
                profile: "power-saver".into()
            }
        );
    }

    #[test]
    fn client_msg_brightness() {
        use crate::model::BrightnessChange;
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"brightness","monitor":"DP-1","value":55}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Brightness {
                monitor: Some("DP-1".into()),
                value: Some(55),
                step: None
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"brightness","monitor":"DP-1","step":-1}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Brightness {
                monitor: Some("DP-1".into()),
                value: None,
                step: Some(-1)
            }
        );
        let m: ClientMsg = serde_json::from_str(r#"{"type":"brightness","step":2}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Brightness {
                monitor: None,
                value: None,
                step: Some(2)
            }
        );
        assert_eq!(
            BrightnessChange::from_parts(Some(55), None),
            Ok(BrightnessChange::Value(55))
        );
        assert_eq!(
            BrightnessChange::from_parts(None, Some(-1)),
            Ok(BrightnessChange::Step(-1))
        );
        assert!(BrightnessChange::from_parts(Some(1), Some(1)).is_err());
        assert!(BrightnessChange::from_parts(None, None).is_err());
        assert!(BrightnessChange::from_parts(Some(101), None).is_err());
    }

    #[test]
    fn share_indicator_json() {
        use crate::model::{ShareIndicator, ShareIndicatorLook, ShareMonitors};
        let v = serde_json::to_value(ShareIndicator {
            look: ShareIndicatorLook::Tab,
            monitors: ShareMonitors::List(vec!["DP-1".into()]),
            frame: true,
            ..Default::default()
        })
        .unwrap();
        assert_eq!(v["look"], "tab");
        assert_eq!(v["monitors"], serde_json::json!(["DP-1"]));
        assert_eq!(v["frame"], true);
    }

    #[test]
    fn osd_json() {
        let v = serde_json::to_value(crate::model::OsdInfo {
            look: crate::model::OsdLook::Card,
            orientation: crate::model::OsdOrientation::Vertical,
            hover: false,
            ..Default::default()
        })
        .unwrap();
        assert_eq!(v["look"], "card");
        assert_eq!(v["orientation"], "vertical");
        assert_eq!(v["hover"], false);
        let old: crate::model::OsdInfo = serde_json::from_str(
            r#"{"enable":true,"entries":[],"hide_delay_ms":2000,"monitor":"focused","monitors":[],"hidden":false}"#,
        )
        .unwrap();
        assert!(old.hover);
    }

    #[test]
    fn replies_leave_state_alone() {
        let mut st = State::default();
        assert!(!st.apply(&Event::WeatherForecastChanged(Default::default())));
        assert!(!st.apply(&Event::Client(ClientMsg::RecordPause)));
        assert!(!st.apply(&Event::ConfigReloaded));
    }

    #[test]
    fn weather_reply_shape() {
        use crate::model::{WeatherCondition, WeatherDay, WeatherForecast, WeatherHour};
        let s = serde_json::to_string(&ServerMsg::Weather(WeatherForecast {
            hourly: vec![WeatherHour {
                time: "2026-11-03T14:00".into(),
                condition: WeatherCondition::Rain,
                temp: 12.0,
                precip: Some(40),
            }],
            daily: vec![WeatherDay {
                date: "2026-11-03".into(),
                condition: WeatherCondition::Rain,
                high: Some(14.2),
                low: Some(8.9),
                sunrise: Some("2026-11-03T06:55".into()),
                sunset: Some("2026-11-03T16:42".into()),
            }],
        }))
        .unwrap();
        assert_eq!(
            s,
            r#"{"type":"weather","hourly":[{"time":"2026-11-03T14:00","condition":"rain","temp":12.0,"precip":40}],"daily":[{"date":"2026-11-03","condition":"rain","high":14.2,"low":8.9,"sunrise":"2026-11-03T06:55","sunset":"2026-11-03T16:42"}]}"#
        );
    }

    #[test]
    fn client_msgs_capture() {
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"screenshot_taken","file":"pick-1-2.png"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::ScreenshotTaken {
                file: "pick-1-2.png".into()
            }
        );
        let m: ClientMsg = serde_json::from_str(r#"{"type":"screenshot_monitor"}"#).unwrap();
        assert_eq!(m, ClientMsg::ScreenshotMonitor);
        let m: ClientMsg = serde_json::from_str(
            r#"{"type":"record","region":true,"sound":false,"clipboard":true}"#,
        )
        .unwrap();
        assert_eq!(
            m,
            ClientMsg::Record {
                region: true,
                sound: false,
                clipboard: true
            }
        );
        let m: ClientMsg = serde_json::from_str(r#"{"type":"record_pause"}"#).unwrap();
        assert_eq!(m, ClientMsg::RecordPause);
        let m: ClientMsg = serde_json::from_str(r#"{"type":"clip_save"}"#).unwrap();
        assert_eq!(m, ClientMsg::ClipSave);
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"screenshot_of","monitor":"DP-1"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::ScreenshotOf {
                monitor: "DP-1".into()
            }
        );
        let m: ClientMsg =
            serde_json::from_str(r#"{"type":"own_capture","monitors":["DP-1"]}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::OwnCapture {
                monitors: vec!["DP-1".into()],
                windows: vec![]
            }
        );
        assert_eq!(
            serde_json::to_string(&ServerMsg::OwnCaptureOk).unwrap(),
            r#"{"type":"own_capture_ok"}"#
        );
    }

    #[test]
    fn client_msg_weather() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"weather"}"#).unwrap();
        assert_eq!(m, ClientMsg::Weather);
    }

    #[test]
    fn weather_current_json() {
        use crate::model::{WeatherCondition, WeatherCurrent};
        let c = WeatherCurrent {
            condition: WeatherCondition::Rain,
            is_day: true,
            temp: 12.3,
            feels_like: 10.1,
            humidity: 81,
            wind: 14.0,
            high: Some(14.2),
            low: None,
            updated: 1793750000,
        };
        assert_eq!(
            serde_json::to_string(&c).unwrap(),
            r#"{"condition":"rain","is_day":true,"temp":12.3,"feels_like":10.1,"humidity":81,"wind":14.0,"high":14.2,"low":null,"updated":1793750000}"#
        );
    }

    #[test]
    fn mode_name_matches_serde() {
        use crate::model::Mode;
        for m in [Mode::Gaming, Mode::Sharing, Mode::Locked] {
            let s = serde_json::to_string(&m).unwrap();
            assert_eq!(s, format!("\"{}\"", m.name()));
        }
    }

    #[test]
    fn settings_names_a_page_or_none() {
        let m: ClientMsg = serde_json::from_str(r#"{"type":"settings","page":"wifi"}"#).unwrap();
        assert_eq!(
            m,
            ClientMsg::Settings {
                page: Some("wifi".into())
            }
        );
        let m: ClientMsg = serde_json::from_str(r#"{"type":"settings"}"#).unwrap();
        assert_eq!(m, ClientMsg::Settings { page: None });
    }
}

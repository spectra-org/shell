use std::path::PathBuf;

use anyhow::Context;
use serde::Deserialize;

#[derive(Default, Deserialize, schemars::JsonSchema)]
#[serde(default)]
pub struct Config {
    /// `[gaming]`: game detection, game mode and the game overlay.
    pub gaming: spectra_gaming::Config,
    /// `[stats]`: the system stats panel of game mode.
    pub stats: spectra_stats::Config,
    /// `[monitors]`: which monitor is main, comms and media.
    pub monitors: spectra_monitors::Config,
    /// `[displays]`: the Displays page, profiles per set of monitors and the
    /// window rescue (182).
    pub displays: spectra_monitors::displays::Config,
    /// `[sharing]`: screen-share detection and its indicator.
    pub sharing: Sharing,
    /// `[notifications]`: the notification server, popups and history.
    pub notifications: spectra_notifications::Config,
    /// `[launcher]`: the app launcher and its modes.
    pub launcher: spectra_launcher::Config,
    /// `[bar]`: the bar.
    pub bar: spectra_bar::Config,
    /// `[wallpaper]`: wallpapers per monitor, picker, modes, rotation.
    pub wallpaper: spectra_wallpaper::Config,
    /// `[lock]`: the lockscreen.
    pub lock: spectra_lock::Config,
    /// `[fingerprint]`: the window to add and remove fingers (fprintd).
    pub fingerprint: spectra_fingerprint::Config,
    /// `[idle]`: what happens when the session is idle.
    pub idle: spectra_idle::Config,
    /// `[power]`: the laptop battery and the power profile.
    pub power: spectra_power::Config,
    /// `[radios]`: airplane mode and Bluetooth pairing.
    pub radios: spectra_radios::Config,
    /// `[lid]`: what closing the laptop lid does.
    pub lid: spectra_hyprland::lid::LidConfig,
    /// `[osd]`: the volume, brightness and mic OSD.
    pub osd: spectra_osd::Config,
    /// `[theme]`: the colour scheme.
    pub theme: spectra_theme::ThemeConfig,
    /// `[look]`: style and font of the minimal design.
    pub look: spectra_theme::LookConfig,
    /// `[designs.<name>]`: each design's own settings: its layout, the ids
    /// in its slots (198).
    pub designs: spectra_bar::layout::Designs,
    /// `[media]`: the MPRIS player and the media widget.
    pub media: spectra_media::Config,
    /// `[brightness]`: monitor brightness via ddcutil/brightnessctl.
    pub brightness: spectra_brightness::Config,
    /// `[weather]`: weather from Open-Meteo, its widget and entries.
    pub weather: spectra_weather::Config,
    /// `[clock]`: the big clock, the lock's clock on the desktop.
    pub clock: spectra_clock::Config,
    /// `[welcome]`: the welcome on the first login.
    pub welcome: spectra_welcome::Config,
    /// `[calendar]`: the calendar app; calendar.toml wins when it exists.
    pub calendar: spectra_calendar_core::Config,
    /// `[music]`: the music app; music.toml wins when it exists.
    pub music: spectra_music_core::Config,
    /// `[home]`: the Home Assistant app; validated here, the home
    /// service reads it (or home.toml).
    pub home: spectra_home_core::Config,
    /// `[connect]`: the connect app (170); validated here, the connect service
    /// and the daemon's connect client read it (or connect.toml).
    pub connect: spectra_connect_core::Config,
    /// `[apps]`: how the shell shows music, calendar and home without an
    /// account.
    pub apps: spectra_core::model::AppsInfo,
    /// `[screenshot]`: screenshots.
    pub screenshot: spectra_capture::ScreenshotConfig,
    /// `[record]`: screen recording.
    pub record: spectra_capture::RecordConfig,
    /// `[compat]`: switches for working with other shells' setups.
    pub compat: Compat,
    /// `[dock]`: settings for every dock.
    pub dock: Dock,
    /// `[polkit]`: the shell as the session's polkit agent.
    pub polkit: Polkit,
    /// `[shell]`: how the shell's Quickshell process renders.
    pub shell: crate::shell::env::ShellConfig,
    /// `[window]`: the shell's own app windows (home, settings, welcome, plugins).
    pub window: WindowConfig,
    /// `[reactions]`: which shipped modes are in use (127).
    pub reactions: spectra_rules::model::Reactions,
    /// `[modes.<name>]`: your own modes, and changes to a preset's keys (127).
    pub modes: std::collections::BTreeMap<
        spectra_core::model::Mode,
        spectra_rules::model::Raw<spectra_rules::model::ModeDef>,
    >,
    /// `[[rules]]`: when a trigger fires and every condition holds, run
    /// the actions in order (127).
    pub rules: Vec<spectra_rules::model::Raw<spectra_rules::model::Rule>>,
    /// `[privacy]`: what a screen share hides (130).
    pub privacy: spectra_rules::model::Privacy,
    /// `[router]`: the node router (196): which node provides each `single`
    /// contract.
    pub router: spectra_router::Config,
    /// `[plugins.<name>]`: plugins (a program, a look or both) and their
    /// settings; small ones defined in config.toml are `[[bar.custom]]`.
    pub plugins: spectra_plugins::Plugins,
    /// What was left out of the file while loading it, for the log
    /// and `config_warnings` in the state.
    #[serde(skip)]
    pub warnings: Vec<String>,
    /// The user's own modes and rules: `rules.d/*.toml` beside the file (127).
    #[serde(skip)]
    pub user_rules: Vec<(String, spectra_rules::user::UserFile)>,
    /// The keys the file sets, as written (Settings' read-only rows, 178).
    #[serde(skip)]
    pub set: toml::Table,
}

/// `[window]`: the title bar and buttons of the shell's own app windows.
#[derive(Default, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct WindowConfig {
    /// The title bar and buttons: `auto` is the windows' own minimize,
    /// maximize and close on a floating desktop (KDE, GNOME) and none on
    /// a tiling one.
    pub decorations: spectra_core::model::Decorations,
}

/// `[compat]`: switches for working with other shells' setups. Too small
/// for a crate; the daemon publishes it as `CompatChanged`.
#[derive(Default, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Compat {
    /// Answer Caelestia's Hyprland globals (caelestia:launcher, lock,
    /// screenshot, brightnessUp, brightnessDown) like the spectra: ones.
    pub caelestia_shortcuts: bool,
}

/// `[polkit]`: the shell's own authentication dialog. Too small for a
/// crate; the daemon publishes it as the state's `polkit`.
#[derive(Default, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Polkit {
    /// Register the shell as the session's polkit agent (the dialog for
    /// pkexec, systemctl, enrolling a finger). Off by default: a session
    /// has one agent, so stop any other (polkit-gnome, hyprpolkitagent)
    /// first; while another one holds the session the shell shows nothing
    /// and logs it once.
    pub enable: bool,
    /// Whether the dialog's Details start `collapsed` or `open`.
    pub details: spectra_core::model::PolkitDetails,
}

/// `[dock]`: settings for every dock. Too small for a crate; the
/// daemon publishes it as `DockInfoChanged`.
#[derive(Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Dock {
    pub separate: spectra_core::model::DockSeparate,
    /// Which docks retract: hidden and reserving nothing until the
    /// `spectra:dock` global opens them on the focused monitor. "main"
    /// (default): a dock that lands on the main monitor (also a widget whose
    /// monitor falls back onto it); "always"; "never" (always shown).
    pub retract: spectra_core::model::DockRetract,
    /// An opened retracting dock stays until `spectra:dock` again (default
    /// true; it never takes the keyboard). false: it closes on Esc or a
    /// click outside, like a popout.
    pub stay_open: bool,
    /// An opened retracting dock: "reserve" (default) takes its column back,
    /// the windows make room; "overlay" slides over the windows.
    pub open: spectra_core::model::DockOpen,
}

impl Default for Dock {
    fn default() -> Self {
        Dock {
            separate: Default::default(),
            retract: Default::default(),
            stay_open: true,
            open: Default::default(),
        }
    }
}

#[derive(Deserialize, schemars::JsonSchema)]
#[serde(default)]
pub struct Sharing {
    /// How long a share must be on before sharing mode starts, in ms (default 2000; 0 = at once).
    pub show_delay_ms: u64,
    /// How long all shares must be off before sharing mode ends, in ms (default
    /// 2000); bridges the share picker's preview flicker.
    pub hide_delay_ms: u64,
    /// `[sharing.indicator]`: how the shell shows a share.
    pub indicator: spectra_core::model::ShareIndicator,
    /// `[sharing.picker]`: Spectra's own screen-share picker (when xdph runs
    /// spectra-share-picker); read by the picker, checked here.
    pub picker: spectra_share_picker::config::Config,
}

impl Default for Sharing {
    fn default() -> Self {
        let d = spectra_sharing::Config::default();
        Self {
            show_delay_ms: d.show_delay_ms,
            hide_delay_ms: d.hide_delay_ms,
            indicator: Default::default(),
            picker: Default::default(),
        }
    }
}

/// The config file: `SPECTRA_CONFIG`, else `$XDG_CONFIG_HOME/spectra/config.toml`,
/// else `$HOME/.config/spectra/config.toml`; `None` without HOME.
pub fn path() -> Option<PathBuf> {
    if let Some(p) = std::env::var_os("SPECTRA_CONFIG") {
        return Some(p.into());
    }
    let base = match std::env::var_os("XDG_CONFIG_HOME") {
        Some(x) if !x.is_empty() => PathBuf::from(x),
        _ => PathBuf::from(std::env::var_os("HOME")?).join(".config"),
    };
    Some(base.join("spectra/config.toml"))
}

pub fn load() -> anyhow::Result<Config> {
    match path() {
        Some(p) => load_from(&p),
        None => Ok(Config::default()),
    }
}

pub fn load_from(path: &std::path::Path) -> anyhow::Result<Config> {
    let text = match std::fs::read_to_string(path) {
        Ok(t) => t,
        // No file: the defaults, and still the user's rules.d.
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => String::new(),
        Err(e) => return Err(e).with_context(|| format!("reading {}", path.display())),
    };
    let mut cfg: Config =
        toml::from_str(&text).with_context(|| format!("parsing {}", path.display()))?;
    cfg.set = toml::from_str(&text).unwrap_or_default();
    // Plugin folders: `src`, or the `plugins` folder beside this file.
    let plugin_warnings = spectra_plugins::qml::discover::discover(
        &mut cfg.plugins,
        path.parent().unwrap_or(std::path::Path::new(".")),
    );
    // Minimal's layout fills its bar; unset, `[bar] entries` do.
    cfg.bar.layout = cfg.designs.minimal.layout.clone();
    let entries_set = cfg.set.get("bar").and_then(|b| b.get("entries")).is_some();
    cfg.warnings = cfg.bar.layout_warnings(entries_set);
    cfg.warnings.extend(plugin_warnings);
    let (user, w) = spectra_rules::user::load(&spectra_rules::user::dir(path));
    cfg.user_rules = user;
    cfg.warnings.extend(w);
    cfg.warnings.extend(cfg.lock.drop_unknown_entries());
    cfg.warnings.extend(cfg.wallpaper.missing_private());
    cfg.gaming
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.launcher
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.bar
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    spectra_plugins::config::validate(&cfg.plugins, &cfg.bar.custom)
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.wallpaper
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.lock
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.media
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.osd
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.theme
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.brightness
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.weather
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.clock
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.welcome
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.calendar
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.music
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.connect
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.home
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.screenshot
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.record
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.idle
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.power
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.sharing
        .indicator
        .validate()
        .map_err(anyhow::Error::msg)
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.sharing
        .picker
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    Ok(cfg)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn missing_config_gives_defaults() {
        let dir = tempfile::tempdir().unwrap();
        let c = load_from(&dir.path().join("nope.toml")).unwrap();
        assert_eq!(c.gaming.games.len(), 2);
    }

    #[test]
    fn bar_ids_stay_and_the_layout_wins() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[bar]\nentries = [\"clock\", \"home\", \"clokc\"]\n[lock]\nentries = [\"home\", \"clock\"]\n",
        )
        .unwrap();
        let c = load_from(&p).unwrap();
        assert_eq!(c.bar.base().entries, ["clock", "home", "clokc"]);
        assert_eq!(c.lock.entries, ["clock"]);
        assert_eq!(c.warnings, ["lock: unknown entry \"home\" (left out)"]);
        std::fs::write(
            &p,
            "[bar]\nentries = [\"clock\"]\n[designs.minimal.layout]\nbar = [\"workspaces\", [\"wifi\", \"battery\"]]\n",
        )
        .unwrap();
        let c = load_from(&p).unwrap();
        assert_eq!(c.bar.base().entries, ["workspaces", "wifi", "battery"]);
        assert_eq!(c.bar.base().groups, [[1, 2]]);
        assert_eq!(
            c.warnings,
            ["designs.minimal.layout.bar replaces bar.entries (both set)"]
        );
        assert!(
            load_from(&dir.path().join("nope.toml"))
                .unwrap()
                .warnings
                .is_empty()
        );
    }

    #[test]
    fn parses_stats_monitor() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[stats]\nmonitor = \"DP-2\"\n").unwrap();
        assert_eq!(
            load_from(&p).unwrap().stats.monitor.as_deref(),
            Some("DP-2")
        );
    }

    #[test]
    fn parses_monitors_comms() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[monitors]\ncomms = \"DP-3\"\n").unwrap();
        assert_eq!(
            load_from(&p).unwrap().monitors.comms.as_deref(),
            Some("DP-3")
        );
    }

    #[test]
    fn parses_monitors_roles() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[monitors]\nmain = \"DP-1\"\ncomms = \"desc:AOC CQ27G4\"\nmedia = \"HDMI-A-1\"\n",
        )
        .unwrap();
        let m = load_from(&p).unwrap().monitors;
        assert_eq!(m.main.as_deref(), Some("DP-1"));
        assert_eq!(m.comms.as_deref(), Some("desc:AOC CQ27G4"));
        assert_eq!(m.media.as_deref(), Some("HDMI-A-1"));
    }

    #[test]
    fn parses_sharing_delays() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[sharing]\nshow_delay_ms = 300\nhide_delay_ms = 4000\n").unwrap();
        let c = load_from(&p).unwrap();
        assert_eq!(c.sharing.show_delay_ms, 300);
        assert_eq!(c.sharing.hide_delay_ms, 4000);
        let d = load_from(&dir.path().join("nope.toml")).unwrap();
        assert_eq!(d.sharing.show_delay_ms, 2000);
        assert_eq!(d.sharing.hide_delay_ms, 2000);
    }

    #[test]
    fn parses_sharing_indicator() {
        use spectra_core::model::{
            ShareFrameMonitors as F, ShareIndicatorLook as L, ShareMonitors as M, ShareScope as S,
        };
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        // Defaults: a chip on every bar.
        let d = load_from(&dir.path().join("nope.toml")).unwrap();
        let i = d.sharing.indicator;
        assert_eq!(i.look, L::Chip);
        assert_eq!(i.monitors, M::Scope(S::All));
        assert!(i.frame);
        assert_eq!(i.frame_monitors, F::Shared);
        use spectra_core::model::ShareWorkspaceMark as W;
        assert_eq!(i.workspace_mark, W::Encase);
        for (v, want) in [
            ("encase", W::Encase),
            ("tint", W::Tint),
            ("dot", W::Dot),
            ("none", W::None),
        ] {
            std::fs::write(
                &p,
                format!("[sharing.indicator]\nworkspace_mark = \"{v}\"\n"),
            )
            .unwrap();
            assert_eq!(
                load_from(&p).unwrap().sharing.indicator.workspace_mark,
                want
            );
        }
        std::fs::write(&p, "[sharing.indicator]\nworkspace_mark = true\n").unwrap();
        assert!(load_from(&p).is_err());
        for (v, want) in [
            ("chip", L::Chip),
            ("tab", L::Tab),
            ("bar", L::Bar),
            ("none", L::None),
        ] {
            std::fs::write(&p, format!("[sharing.indicator]\nlook = \"{v}\"\n")).unwrap();
            assert_eq!(load_from(&p).unwrap().sharing.indicator.look, want);
        }
        for (v, want) in [("all", S::All), ("shared", S::Shared), ("comms", S::Comms)] {
            std::fs::write(&p, format!("[sharing.indicator]\nmonitors = \"{v}\"\n")).unwrap();
            assert_eq!(
                load_from(&p).unwrap().sharing.indicator.monitors,
                M::Scope(want)
            );
        }
        std::fs::write(
            &p,
            "[sharing]\nshow_delay_ms = 100\n[sharing.indicator]\nmonitors = [\"DP-1\", \"DP-3\"]\nframe = true\nframe_monitors = \"all\"\n",
        )
        .unwrap();
        let c = load_from(&p).unwrap();
        assert_eq!(c.sharing.show_delay_ms, 100);
        let i = c.sharing.indicator;
        assert_eq!(i.monitors, M::List(vec!["DP-1".into(), "DP-3".into()]));
        assert!(i.frame);
        assert_eq!(i.frame_monitors, F::All);
        // Unknown looks and scopes are errors.
        for bad in [
            "[sharing.indicator]\nlook = \"strip\"\n",
            "[sharing.indicator]\nmonitors = \"some\"\n",
            "[sharing.indicator]\nmonitors = []\n",
            "[sharing.indicator]\nmonitors = [\"\"]\n",
            "[sharing.indicator]\nframe_monitors = \"comms\"\n",
            "[sharing.indicator]\nlok = \"chip\"\n",
        ] {
            std::fs::write(&p, bad).unwrap();
            assert!(load_from(&p).is_err(), "{bad}");
        }
    }

    #[test]
    fn parses_stats_gpu() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[stats]\ngpu = \"card1\"\n").unwrap();
        assert_eq!(load_from(&p).unwrap().stats.gpu.as_deref(), Some("card1"));
    }

    #[test]
    fn parse_error_names_path() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[stats\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("c.toml"), "{e}");
    }

    #[test]
    fn parses_notifications() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[notifications]\nenable = true\ndefault_timeout_ms = 8000\n",
        )
        .unwrap();
        let n = load_from(&p).unwrap().notifications;
        assert!(n.enable);
        assert_eq!(n.default_timeout_ms, 8000);
        let d = load_from(&dir.path().join("nope.toml")).unwrap();
        assert!(!d.notifications.enable);
        assert_eq!(d.notifications.default_timeout_ms, 5000);
    }

    #[test]
    fn parses_notification_click() {
        use spectra_core::model::FocusHow;
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[notifications]\nfocus = \"bring\"\n[notifications.history]\nkeep_clicked = true\nkeep_dismissed = true\n",
        )
        .unwrap();
        let n = load_from(&p).unwrap().notifications;
        assert_eq!(n.focus, FocusHow::Bring);
        assert!(n.history.keep_clicked);
        assert!(n.history.keep_dismissed);
        let d = load_from(&dir.path().join("nope.toml")).unwrap();
        assert_eq!(d.notifications.focus, FocusHow::Switch);
        assert!(!d.notifications.history.keep_clicked);
        assert!(!d.notifications.history.keep_dismissed);
        std::fs::write(&p, "[notifications]\nfocus = \"jump\"\n").unwrap();
        assert!(load_from(&p).is_err());
    }

    #[test]
    fn parses_notification_rules() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[[notifications.rules]]\napp = \"Spotify\"\naction = \"ignore\"\n\n\
             [[notifications.rules]]\nurgency = \"low\"\ncategory = \"im\"\naction = \"popup_only\"\n",
        )
        .unwrap();
        let r = load_from(&p).unwrap().notifications.rules;
        assert_eq!(r.len(), 2);
        assert_eq!(r[0].app.as_deref(), Some("Spotify"));
        assert_eq!(
            r[0].action,
            spectra_notifications::store::RuleAction::Ignore
        );
        assert_eq!(r[1].urgency, Some(spectra_core::model::Urgency::Low));
        assert_eq!(r[1].category.as_deref(), Some("im"));
    }

    #[test]
    fn parses_history_look_and_place() {
        use spectra_core::model::{HistoryLook, HistoryPlace};
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[notifications.history]\nlook = \"filters\"\nplace = \"float\"\nsplit_by_image = [\"vivaldi-stable\"]\nno_split = [\"zen\"]\n",
        )
        .unwrap();
        let h = load_from(&p).unwrap().notifications.history;
        assert_eq!(h.look, HistoryLook::Filters);
        assert_eq!(h.place, HistoryPlace::Float);
        assert_eq!(h.split_by_image, vec!["vivaldi-stable".to_string()]);
        assert_eq!(h.no_split, vec!["zen".to_string()]);
        let d = load_from(&dir.path().join("nope.toml")).unwrap();
        assert_eq!(d.notifications.history.look, HistoryLook::Stacks);
        assert_eq!(d.notifications.history.place, HistoryPlace::Drawer);
        for (look, want) in [
            ("stacks", HistoryLook::Stacks),
            ("caelestia", HistoryLook::Caelestia),
            ("cards", HistoryLook::Cards),
            ("timeline", HistoryLook::Timeline),
            ("filters", HistoryLook::Filters),
        ] {
            std::fs::write(&p, format!("[notifications.history]\nlook = \"{look}\"\n")).unwrap();
            assert_eq!(load_from(&p).unwrap().notifications.history.look, want);
        }
        for body in [
            "[notifications.history]\nlook = \"list\"\n",
            "[notifications.history]\nlok = \"stacks\"\n",
        ] {
            std::fs::write(&p, body).unwrap();
            assert!(load_from(&p).is_err(), "accepted: {body}");
        }
        // An unknown look is an error that names the looks there are.
        std::fs::write(&p, "[notifications.history]\nlook = \"grouped\"\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().expect("grouped accepted"));
        assert!(
            e.contains("grouped") && e.contains("stacks") && e.contains("caelestia"),
            "{e}"
        );
    }

    #[test]
    fn rule_typo_fails() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        for body in [
            "[[notifications.rules]]\napp = \"x\"\naction = \"ignroe\"\n",
            "[[notifications.rules]]\nappp = \"x\"\naction = \"ignore\"\n",
        ] {
            std::fs::write(&p, body).unwrap();
            let Err(e) = load_from(&p) else {
                panic!("typo accepted: {body}")
            };
            let e = format!("{e:#}");
            assert!(e.contains("c.toml"), "{e}");
        }
    }

    #[test]
    fn launcher_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[launcher]\nhidden = [\"yazi\"]\nterminal = [\"foot\"]\n",
        )
        .unwrap();
        let l = load_from(&p).unwrap().launcher;
        assert_eq!(l.hidden, vec!["yazi".to_string()]);
        assert_eq!(l.terminal, vec!["foot".to_string()]);
        let d = load_from(&dir.path().join("nope.toml")).unwrap().launcher;
        assert!(d.hidden.is_empty());
        assert_eq!(d.terminal, vec!["kitty".to_string()]);
    }

    #[test]
    fn launcher_empty_terminal_rejected() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[launcher]\nterminal = []\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("c.toml") && e.contains("terminal"), "{e}");
    }

    #[test]
    fn bar_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[bar]\nposition = \"right\"\n\n\
             [[bar.tray.groups]]\nname = \"chat\"\nitems = [\"discord\"]\ncollapsed = true\n\n\
             [[bar.monitors]]\nmatch = \"comms\"\nenable = false\n",
        )
        .unwrap();
        let b = load_from(&p).unwrap().bar;
        assert_eq!(b.position, spectra_core::model::BarPosition::Right);
        assert_eq!(b.tray.groups.len(), 1);
        assert_eq!(b.tray.groups[0].name.as_deref(), Some("chat"));
        assert_eq!(b.tray.groups[0].items, vec!["discord".to_string()]);
        assert!(b.tray.groups[0].collapsed);
        assert_eq!(b.monitors.len(), 1);
        assert_eq!(b.monitors[0].matcher, "comms");
        assert_eq!(b.monitors[0].enable, Some(false));
        let d = load_from(&dir.path().join("nope.toml")).unwrap().bar;
        assert!(d.enable);
        assert_eq!(d.position, spectra_core::model::BarPosition::Left);
        assert_eq!(d.entries.len(), 6);
        assert!(d.monitors.is_empty());
    }

    #[test]
    fn bar_unnamed_group_serializes_null_name() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[[bar.tray.groups]]\nitems = [\"discord\"]\n").unwrap();
        let b = load_from(&p).unwrap().bar;
        let json = serde_json::to_string(&b.tray.groups[0]).unwrap();
        assert!(json.contains("\"name\":null"), "{json}");
        assert!(json.contains("\"collapsed\":false"), "{json}");
    }

    #[test]
    fn bar_invalid_rejected() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        for body in [
            "[bar]\nclock = { format = \"\" }\n",
            "[bar]\nposision = \"left\"\n",
        ] {
            std::fs::write(&p, body).unwrap();
            let Err(e) = load_from(&p) else {
                panic!("typo accepted: {body}")
            };
            let e = format!("{e:#}");
            assert!(e.contains("c.toml"), "{e}");
        }
    }

    #[test]
    fn wallpaper_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[wallpaper]\ndir = \"/w\"\n[wallpaper.modes]\nsharing = \"s.jpg\"\n",
        )
        .unwrap();
        let w = load_from(&p).unwrap().wallpaper;
        assert_eq!(w.dir, "/w");
        assert_eq!(
            w.modes
                .get(&spectra_core::model::Mode::Sharing)
                .map(String::as_str),
            Some("s.jpg")
        );
    }

    #[test]
    fn wallpaper_invalid_rejected() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[wallpaper]\nrotation = { minutes = 0 }\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("wallpaper: rotation.minutes"), "{e}");
    }

    #[test]
    fn lock_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[lock]\ninput = \"focused\"\n[[lock.monitors]]\nmatch = \"comms\"\nblur = 0\n",
        )
        .unwrap();
        let l = load_from(&p).unwrap().lock;
        assert_eq!(l.input, "focused");
        assert_eq!(l.monitors[0].blur, Some(0));
    }

    #[test]
    fn theme_and_look_sections_parse() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[theme]\nscheme = \"mine\"\n[look]\nstyle = \"flat\"\n").unwrap();
        let c = load_from(&p).unwrap();
        assert_eq!(c.theme.scheme, "mine");
        assert_eq!(c.look.style, spectra_core::model::LookStyle::Flat);
        std::fs::write(&p, "[theme]\nscheme = \"../x\"\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("theme: scheme"), "{e}");
        std::fs::write(&p, "[look]\nstyle = \"neon\"\n").unwrap();
        assert!(load_from(&p).is_err());
    }

    #[test]
    fn compat_section_parses() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("c.toml");
        assert!(!load_from(&p).unwrap().compat.caelestia_shortcuts);
        std::fs::write(&p, "[compat]\ncaelestia_shortcuts = true\n").unwrap();
        assert!(load_from(&p).unwrap().compat.caelestia_shortcuts);
        std::fs::write(&p, "[compat]\ncaelestia_shortcut = true\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("caelestia_shortcut"), "{e}");
        std::fs::write(&p, "[compat]\ncaelestia_shortcuts = 1\n").unwrap();
        assert!(load_from(&p).is_err());
    }

    #[test]
    fn polkit_section_parses() {
        use spectra_core::model::PolkitDetails;
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("c.toml");
        let c = load_from(&p).unwrap();
        assert!(!c.polkit.enable);
        assert_eq!(c.polkit.details, PolkitDetails::Collapsed);
        std::fs::write(&p, "[polkit]\nenable = true\ndetails = \"open\"\n").unwrap();
        let c = load_from(&p).unwrap();
        assert!(c.polkit.enable);
        assert_eq!(c.polkit.details, PolkitDetails::Open);
        std::fs::write(&p, "[polkit]\ndetails = \"wide\"\n").unwrap();
        assert!(load_from(&p).is_err());
        std::fs::write(&p, "[polkit]\nenabled = true\n").unwrap();
        assert!(load_from(&p).is_err());
    }

    #[test]
    fn dock_section_parses() {
        use spectra_core::model::DockSeparate;
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("c.toml");
        assert_eq!(load_from(&p).unwrap().dock.separate, DockSeparate::Spaced);
        for (v, want) in [
            ("spaced", DockSeparate::Spaced),
            ("hairline", DockSeparate::Hairline),
            ("cards", DockSeparate::Cards),
        ] {
            std::fs::write(&p, format!("[dock]\nseparate = \"{v}\"\n")).unwrap();
            assert_eq!(load_from(&p).unwrap().dock.separate, want);
        }
        std::fs::write(&p, "[dock]\nseparate = \"lines\"\n").unwrap();
        assert!(load_from(&p).is_err());
        std::fs::write(&p, "[dock]\nseperate = \"cards\"\n").unwrap();
        assert!(load_from(&p).is_err());
    }

    #[test]
    fn dock_retract_parses() {
        use spectra_core::model::{DockOpen, DockRetract};
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("c.toml");
        let c = load_from(&p).unwrap().dock;
        assert_eq!(c.retract, DockRetract::Main);
        assert!(c.stay_open);
        assert_eq!(c.open, DockOpen::Reserve);
        std::fs::write(
            &p,
            "[dock]\nretract = \"always\"\nstay_open = false\nopen = \"overlay\"\n",
        )
        .unwrap();
        let c = load_from(&p).unwrap().dock;
        assert_eq!(c.retract, DockRetract::Always);
        assert!(!c.stay_open);
        assert_eq!(c.open, DockOpen::Overlay);
        std::fs::write(&p, "[dock]\nretract = \"never\"\n").unwrap();
        assert_eq!(load_from(&p).unwrap().dock.retract, DockRetract::Never);
        for bad in ["retract = \"left\"", "open = \"push\"", "stay_open = 1"] {
            std::fs::write(&p, format!("[dock]\n{bad}\n")).unwrap();
            assert!(load_from(&p).is_err(), "{bad}");
        }
    }

    #[test]
    fn osd_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[osd]\nmonitor = \"main\"\nentries = [\"mic\"]\n[osd.modes]\ngaming = \"hidden\"\n",
        )
        .unwrap();
        let o = load_from(&p).unwrap().osd;
        assert_eq!(o.monitor, "main");
        assert_eq!(o.entries, vec!["mic"]);
        assert_eq!(o.modes["gaming"], spectra_osd::ModeView::Hidden);
        std::fs::write(&p, "[osd]\nhide_delay_ms = 1\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("osd: hide_delay_ms"), "{e}");
        std::fs::write(&p, "[osd]\nlook = \"card\"\norientation = \"horizontal\"\n").unwrap();
        let o = load_from(&p).unwrap().osd;
        assert_eq!(o.look, spectra_osd::OsdLook::Card);
        assert_eq!(o.orientation, spectra_osd::OsdOrientation::Horizontal);
        std::fs::write(&p, "[osd]\nlook = \"oval\"\n").unwrap();
        assert!(load_from(&p).is_err());
        std::fs::write(&p, "[osd]\norientation = \"up\"\n").unwrap();
        assert!(load_from(&p).is_err());
        std::fs::write(&p, "[osd]\nhover = false\n").unwrap();
        assert!(!load_from(&p).unwrap().osd.hover);
    }

    #[test]
    fn clock_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[clock.widget]\nenable = true\nmonitor = \"right-of-main\"\n[clock.modes]\ngaming = \"hidden\"\n",
        )
        .unwrap();
        let c = load_from(&p).unwrap().clock;
        assert!(c.widget.enable);
        assert_eq!(c.widget.monitor, "right-of-main");
        assert_eq!(c.modes["gaming"], spectra_clock::ModeView::Hidden);
        std::fs::write(&p, "[clock.widget]\nmonitor = \"\"\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("clock: widget.monitor"), "{e}");
    }

    #[test]
    fn media_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[media]\nplayer = \"prefer\"\nprefer = [\"YT Music\"]\n[media.widget]\nposition = \"top-left\"\n[media.modes]\nsharing = \"hidden\"\n",
        )
        .unwrap();
        let m = load_from(&p).unwrap().media;
        assert_eq!(m.prefer, vec!["YT Music"]);
        assert_eq!(m.widget.position, spectra_media::Position::TopLeft);
        assert_eq!(m.modes["sharing"], spectra_media::ModeView::Hidden);
        std::fs::write(&p, "[media]\nplayr = \"follow\"\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("unknown field `playr`"), "{e}");
    }

    #[test]
    fn connect_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[connect]\ndevices = [\"Pixel 8\", \"*\"]\n[connect.sms]\nmessages = 40\n[connect.menu]\nmax_rows = 4\n",
        )
        .unwrap();
        let c = load_from(&p).unwrap().connect;
        assert_eq!(c.devices, ["Pixel 8", "*"]);
        assert_eq!(c.menu.max_rows, 4);
        assert_eq!(c.sms.messages, 40);
        std::fs::write(&p, "[connect.sms]\nmessages = 0\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("c.toml") && e.contains("1-500"), "{e}");
    }

    #[test]
    fn home_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[home]\nenable = true\nurl = \"https://home.example.invalid\"\narea = \"office\"\n[home.widget]\nplace = \"dock\"\nposition = \"top-right\"\n").unwrap();
        let h = load_from(&p).unwrap().home;
        assert!(h.enable);
        assert_eq!(h.area.as_deref(), Some("office"));
        std::fs::write(&p, "[home]\nurl = \"ftp://x\"\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("c.toml") && e.contains("home: url"), "{e}");
    }

    #[test]
    fn apps_section_parses() {
        use spectra_core::model::NoAccount;
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[apps.home]\nno_account = \"connect\"\n").unwrap();
        let a = load_from(&p).unwrap().apps;
        assert_eq!(a.home.no_account, NoAccount::Connect);
        assert_eq!(a.music.no_account, NoAccount::Hide);
        std::fs::write(&p, "[apps.music]\nno_account = \"ask\"\n").unwrap();
        assert!(load_from(&p).is_err());
    }

    #[test]
    fn music_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[music]\nenable = true\nplace = \"drawer\"\nposition = \"left\"\n[[music.accounts]]\nname = \"home\"\nurl = \"https://music.example.invalid\"\nusername = \"me\"\nproxy_auth = \"basic\"\nproxy_same = true\n[music.modes]\nsharing = \"shown\"\n",
        )
        .unwrap();
        let m = load_from(&p).unwrap().music;
        assert!(m.enable);
        assert_eq!(m.place, spectra_music_core::config::Place::Drawer);
        assert_eq!(
            m.accounts[0].proxy_auth,
            spectra_music_core::config::ProxyAuth::Basic
        );
        std::fs::write(&p, "[music]\nplace = \"drawer\"\nposition = \"center\"\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("c.toml") && e.contains("music: place"), "{e}");
    }

    #[test]
    fn calendar_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[calendar]\nenable = true\n[[calendar.accounts]]\nname = \"cloud\"\nurl = \"https://cloud.example.invalid/remote.php/dav\"\nusername = \"me\"\n[calendar.accounts.calendars]\npersonal = { color = \"teal\" }\n[calendar.widget]\nsize = \"l\"\n[calendar.modes]\nsharing = \"hidden\"\n[calendar.window]\nclose = \"quit\"\nview = \"month\"\n",
        )
        .unwrap();
        let c = load_from(&p).unwrap().calendar;
        assert!(c.enable);
        assert_eq!(c.accounts[0].name, "cloud");
        assert_eq!(c.widget.size, spectra_calendar_core::config::Size::L);
        assert_eq!(
            (c.window.close.as_str(), c.window.view.as_str()),
            ("quit", "month")
        );
        assert!(
            !load_from(&dir.path().join("nope.toml"))
                .unwrap()
                .calendar
                .enable
        );
        std::fs::write(&p, "[calendar]\nrefresh_min = 1\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(
            e.contains("c.toml") && e.contains("calendar: refresh_min"),
            "{e}"
        );
        std::fs::write(
            &p,
            "[[calendar.accounts]]\nname = \"x\"\nurl = \"https://x\"\npassword = \"s\"\n",
        )
        .unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("unknown field `password`"), "{e}");
    }

    #[test]
    fn a_bad_game_pattern_is_a_config_error() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[gaming]\ngames = [\"(\"]\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("c.toml") && e.contains("games pattern"), "{e}");
    }

    #[test]
    fn gaming_session_grace() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        let d = load_from(&dir.path().join("nope.toml")).unwrap().gaming;
        assert_eq!(d.session_grace_s, 300);
        std::fs::write(&p, "[gaming]\nsession_grace_s = 0\n").unwrap();
        assert_eq!(load_from(&p).unwrap().gaming.session_grace_s, 0);
        std::fs::write(&p, "[gaming]\nsession_grace_s = 90000\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("c.toml") && e.contains("session_grace_s"), "{e}");
    }

    #[test]
    fn weather_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[weather]\nlocation = \"48.2,16.4\"\nip_lookup = false\nunits = \"imperial\"\n[weather.widget]\nposition = \"top-left\"\n[weather.modes]\nsharing = \"hidden\"\n",
        )
        .unwrap();
        let w = load_from(&p).unwrap().weather;
        assert_eq!(w.location.as_deref(), Some("48.2,16.4"));
        assert_eq!(w.ip_lookup, spectra_weather::IpLookupKind::Off);
        assert_eq!(w.units, spectra_weather::Units::Imperial);
        assert_eq!(w.widget.position, spectra_weather::Position::TopLeft);
        assert_eq!(w.modes["sharing"], spectra_weather::ModeView::Hidden);
        let d = load_from(&dir.path().join("nope.toml")).unwrap().weather;
        assert!(d.enable);
        std::fs::write(&p, "[weather]\nrefresh_min = 5\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(
            e.contains("c.toml") && e.contains("weather: refresh_min"),
            "{e}"
        );
        std::fs::write(&p, "[weather]\nip_lookup = true\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("c.toml") && e.contains("ip_lookup"), "{e}");
        std::fs::write(&p, "[weather]\nlocatoin = \"x\"\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("unknown field `locatoin`"), "{e}");
    }

    #[test]
    fn capture_sections_parse() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(
            &p,
            "[screenshot]\nafter = [\"clipboard\", \"file\"]\ndir = \"/pics\"\n[record]\ndir = \"/vids\"\nextra_args = [\"-q\", \"high\"]\n",
        )
        .unwrap();
        let c = load_from(&p).unwrap();
        assert_eq!(
            c.screenshot.after,
            vec![
                spectra_capture::After::Clipboard,
                spectra_capture::After::File
            ]
        );
        assert_eq!(c.screenshot.dir, PathBuf::from("/pics"));
        assert_eq!(c.record.extra_args, ["-q", "high"]);
        std::fs::write(&p, "[record]\nrecorder = \"obs\"\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(
            e.contains("c.toml") && e.contains("record: recorder"),
            "{e}"
        );
        std::fs::write(&p, "[screenshot]\nafter = []\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("screenshot: after"), "{e}");
        std::fs::write(&p, "[screenshot]\nenabel = true\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("unknown field `enabel`"), "{e}");
    }

    #[test]
    fn brightness_section_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[brightness]\nstep_percent = 10\nignore = [\"DP-2\"]\n").unwrap();
        let b = load_from(&p).unwrap().brightness;
        assert!(b.enable);
        assert_eq!(b.step_percent, 10);
        assert_eq!(b.ignore, vec!["DP-2".to_string()]);
    }

    #[test]
    fn brightness_invalid_rejected() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[brightness]\nstep_percent = 0\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("brightness: step_percent"), "{e}");
    }

    #[test]
    fn lock_at_start_parses() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[lock]\nat_start = true\n").unwrap();
        assert!(load_from(&p).unwrap().lock.at_start);
    }

    #[test]
    fn lock_invalid_rejected() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[lock]\nblur = 99\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("lock: blur"), "{e}");
    }

    #[test]
    fn idle_section_parses_and_rejects() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[idle]\nmode = \"context\"\nlock_after_min = 5\n").unwrap();
        assert_eq!(load_from(&p).unwrap().idle.lock_after_min, 5);
        std::fs::write(&p, "[idle]\nlock_after_min = 1441\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("idle: lock_after_min"), "{e}");
        std::fs::write(&p, "[idle.battery]\ndim_after = 120\nsuspend_after = 600\n").unwrap();
        assert_eq!(load_from(&p).unwrap().idle.battery.dim_after, Some(120));
    }

    #[test]
    fn power_section_parses_and_rejects() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("c.toml");
        std::fs::write(&p, "[power]\nlow = 20\ncritical = 8\n").unwrap();
        assert_eq!(load_from(&p).unwrap().power.low, 20);
        std::fs::write(&p, "[power]\nlow = 10\ncritical = 10\n").unwrap();
        let e = format!("{:#}", load_from(&p).err().unwrap());
        assert!(e.contains("power: critical"), "{e}");
    }
}

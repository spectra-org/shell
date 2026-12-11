//! Every row of the commands mode, in order: Spectra's own, then the
//! power rows, then the user's.

use spectra_core::model::{LauncherCommand, LauncherCommandKind};

use super::Features;
use super::power::PowerAvail;
use crate::config::Config;

struct Own {
    id: &'static str,
    name: &'static str,
    description: &'static str,
    icon: &'static str,
    keywords: &'static [&'static str],
}

const fn own(
    id: &'static str,
    name: &'static str,
    description: &'static str,
    icon: &'static str,
    keywords: &'static [&'static str],
) -> Own {
    Own {
        id,
        name,
        description,
        icon,
        keywords,
    }
}

/// Spectra's rows whose feature is on (true: always there).
fn spectra_rows(f: Features) -> Vec<Own> {
    let rows: [(bool, Own); 13] = [
        (
            f.notifications,
            own(
                "dnd",
                "Do not disturb",
                "Popups only for critical notifications",
                "do_not_disturb_on",
                &["notifications", "quiet", "focus", "dnd"],
            ),
        ),
        (
            f.notifications,
            own(
                "history",
                "Notification history",
                "Open the notification history",
                "notifications",
                &["notifications"],
            ),
        ),
        (
            true,
            own(
                "mode.gaming",
                "Game mode",
                "Turn game mode on or off",
                "sports_esports",
                &["game", "gaming"],
            ),
        ),
        (
            true,
            own(
                "mode.sharing",
                "Sharing mode",
                "Hide private things as if sharing the screen",
                "visibility_off",
                &["privacy", "share", "stream", "private"],
            ),
        ),
        (
            true,
            own(
                "mode.auto",
                "Modes: automatic",
                "Game and sharing mode follow the screen again",
                "autorenew",
                &["game", "sharing", "auto", "reset"],
            ),
        ),
        (
            f.screenshot,
            own(
                "screenshot",
                "Screenshot",
                "Pick an area or a window",
                "screenshot_region",
                &["capture", "screen", "snip"],
            ),
        ),
        (
            f.screenshot,
            own(
                "screenshot.freeze",
                "Screenshot, frozen",
                "Freeze the screen, then pick",
                "photo_camera",
                &["capture", "screen", "freeze"],
            ),
        ),
        (
            f.screenshot,
            own(
                "screenshot.monitor",
                "Screenshot this monitor",
                "The whole monitor, no picking",
                "screenshot_monitor",
                &["capture", "screen", "monitor"],
            ),
        ),
        (
            f.record,
            own(
                "record",
                "Record screen",
                "Start or stop a recording",
                "radio_button_checked",
                &["video", "capture", "stop", "recording"],
            ),
        ),
        (
            f.record,
            own(
                "record.region",
                "Record an area",
                "Pick an area, then record it",
                "crop_free",
                &["video", "capture", "region"],
            ),
        ),
        (
            f.record,
            own(
                "record.sound",
                "Record with sound",
                "Start or stop a recording with sound",
                "mic",
                &["video", "capture", "audio"],
            ),
        ),
        (
            true,
            own(
                "wallpapers",
                "Wallpapers",
                "Pick a wallpaper per monitor",
                "wallpaper",
                &["background", "picture"],
            ),
        ),
        (
            f.fingerprint,
            own(
                "fingerprints",
                "Fingerprints",
                "Add or remove fingers for the lock and the vault",
                "fingerprint",
                &["finger", "fprintd", "enroll", "reader", "biometric"],
            ),
        ),
    ];
    let mut out: Vec<Own> = rows
        .into_iter()
        .filter(|(on, _)| *on)
        .map(|(_, r)| r)
        .collect();
    out.push(own(
        "wallpaper.random",
        "Random wallpaper",
        "A random picture on every monitor",
        "shuffle",
        &["wallpaper", "background", "shuffle"],
    ));
    out.push(own(
        "welcome",
        "Welcome",
        "Sign-ins and checks of the first login",
        "waving_hand",
        &["onboarding", "setup", "start", "sign in", "checks"],
    ));
    out.extend(SETTINGS);
    out
}

/// The settings window and its pages (178); Fingerprints is reached only
/// inside it.
const SETTINGS: [Own; 6] = [
    own(
        "settings",
        "Settings",
        "Wi-Fi, Bluetooth, devices, fingerprints and accounts",
        "settings",
        &["preferences", "options", "control center"],
    ),
    own(
        "settings.wifi",
        "Wi-Fi settings",
        "Networks and their passwords",
        "wifi",
        &["settings", "network", "wlan", "wireless"],
    ),
    own(
        "settings.bluetooth",
        "Bluetooth settings",
        "Pair, connect and forget devices",
        "bluetooth",
        &["settings", "pair", "headphones"],
    ),
    own(
        "settings.devices",
        "Devices",
        "Phones and computers paired over KDE Connect",
        "devices",
        &["settings", "connect", "phone", "kde connect", "pair"],
    ),
    own(
        "settings.accounts",
        "Accounts",
        "The apps' sign-ins",
        "account_circle",
        &["settings", "sign in", "login", "account"],
    ),
    own(
        "settings.about",
        "About Spectra",
        "Version, config and checks",
        "info",
        &["settings", "version", "config", "checks"],
    ),
];

fn words(k: &[&str]) -> Vec<String> {
    k.iter().map(|s| s.to_string()).collect()
}

pub fn build(cfg: &Config, features: Features, avail: PowerAvail) -> Vec<LauncherCommand> {
    let mut out: Vec<LauncherCommand> = spectra_rows(features)
        .into_iter()
        .map(|r| LauncherCommand {
            id: r.id.into(),
            name: r.name.into(),
            description: r.description.into(),
            icon: r.icon.into(),
            kind: LauncherCommandKind::Shell,
            guarded: false,
            section: "spectra".into(),
            keywords: words(r.keywords),
        })
        .collect();
    for &a in &cfg.power.actions {
        if !a.available(avail) {
            continue;
        }
        let row = a.row();
        let own_command = cfg.power.commands.contains_key(&a);
        let kind = if own_command || a.default_command().is_some() {
            LauncherCommandKind::Run
        } else {
            LauncherCommandKind::Shell
        };
        let mut keywords = words(row.keywords);
        keywords.push("power".into());
        out.push(LauncherCommand {
            id: a.id(),
            name: row.name.into(),
            description: row.description.into(),
            icon: row.icon.into(),
            kind,
            guarded: cfg.power.confirm.contains(&a),
            section: "power".into(),
            keywords,
        });
    }
    for (i, c) in cfg.commands.iter().enumerate() {
        out.push(LauncherCommand {
            id: format!("custom.{i}"),
            name: c.name.clone(),
            description: c.description.clone(),
            icon: c.icon.clone(),
            kind: LauncherCommandKind::Run,
            guarded: c.dangerous,
            section: "custom".into(),
            keywords: Vec::new(),
        });
    }
    out
}

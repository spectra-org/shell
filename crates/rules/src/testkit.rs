//! A registry like the daemon's features give, and config from TOML.

use std::collections::BTreeMap;

use serde::Deserialize;
use spectra_core::bus::Event;
use spectra_core::model::Mode;
use spectra_core::reactions::{NoParams, Registry};

use crate::model::{ModeDef, Raw, Reactions, Rule};

#[derive(Deserialize, schemars::JsonSchema)]
#[allow(dead_code)]
pub struct Pause {
    #[serde(default)]
    restore: bool,
}

pub fn registry() -> Registry {
    Registry::new()
        .condition::<NoParams>("game.active", "A game is on screen", |_, e| match e {
            Event::GameChanged(g) => Some(g.is_some()),
            _ => None,
        })
        .condition::<NoParams>("sharing.active", "A share is on", |_, e| match e {
            Event::SharingChanged(s) => Some(s.is_some()),
            _ => None,
        })
        .condition::<NoParams>("sharing.window_only", "Only windows", |_, e| match e {
            Event::SharingChanged(s) => Some(s.as_ref().is_some_and(|s| s.window)),
            _ => None,
        })
        .condition::<NoParams>("lock.locked", "Locked", |_, e| match e {
            Event::LockChanged(b) => Some(*b),
            _ => None,
        })
        .trigger::<NoParams>("lock.start", "The session locks", |_, e| {
            matches!(e, Event::LockChanged(true)).then(|| serde_json::Value::Null)
        })
        .condition::<NoParams>("sharing.held", "A share holds", |_, e| match e {
            Event::ShareHold(b) => Some(*b),
            _ => None,
        })
        .action::<Pause>("media.pause", "Pause the players")
        .setting("stats.panel", "The stats panel", false)
        .setting("theme.hold", "Theme hold", false)
        .setting("privacy.vault", "Vault rows hidden", false)
        .setting("privacy.share_wallpaper", "Safe wallpaper", false)
        .setting("privacy.notifications", "Popups hidden", false)
        .setting("notifications.dnd", "Do not disturb", false)
        .setting("privacy.lock", "Lock entries at a glance", false)
        .setting("privacy.wallpaper", "Private wallpapers hidden", false)
        .setting("privacy.music", "Music private", false)
        .setting("privacy.calendar", "Calendar private", false)
        .setting("privacy.polkit", "Polkit dialog text hidden", false)
        .setting("privacy.nextcloud", "Nextcloud private", false)
        .setting("idle.hold", "Hold idle actions", false)
        .setting("wallpaper.group", "A wallpaper set", None::<String>)
        .mode_set(Mode::Gaming, "idle.hold", true, "config: idle.except_modes")
        .mode_set(
            Mode::Sharing,
            "idle.hold",
            true,
            "config: idle.except_modes",
        )
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct File {
    reactions: Reactions,
    modes: BTreeMap<Mode, Raw<ModeDef>>,
    rules: Vec<Raw<Rule>>,
}

pub fn source(toml: &str) -> (Reactions, BTreeMap<Mode, Raw<ModeDef>>, Vec<Raw<Rule>>) {
    let f: File = toml::from_str(toml).unwrap();
    (f.reactions, f.modes, f.rules)
}

/// The whole reactions part of a config, `[privacy]` too, compiled.
pub fn compiled(toml: &str) -> crate::Compiled {
    #[derive(Deserialize, Default)]
    #[serde(default)]
    struct WithPrivacy {
        privacy: crate::model::Privacy,
    }
    let (r, m, ru) = source(toml);
    let p: WithPrivacy = toml::from_str(toml).unwrap();
    crate::compile(
        crate::Source {
            reactions: &r,
            modes: &m,
            rules: &ru,
            share: &p.privacy.share,
            user: &[],
        },
        registry(),
    )
}

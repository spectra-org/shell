use spectra_core::model::LauncherCommandKind;

use super::power::{PowerAction, PowerAvail};
use super::{Features, argv, home_words, registry};
use crate::config::Config;

fn ids(cfg: &Config, f: Features, a: PowerAvail) -> Vec<String> {
    registry::build(cfg, f, a)
        .into_iter()
        .map(|c| c.id)
        .collect()
}

const ALL: Features = Features {
    notifications: true,
    screenshot: true,
    record: true,
};

#[test]
fn rows_follow_features() {
    let none = ids(
        &Config::default(),
        Features::default(),
        PowerAvail::default(),
    );
    assert!(!none.contains(&"dnd".to_string()));
    assert!(none.contains(&"mode.gaming".to_string()));
    assert!(none.contains(&"wallpapers".to_string()));
    let all = ids(&Config::default(), ALL, PowerAvail::default());
    for id in ["dnd", "history", "screenshot", "record.region"] {
        assert!(all.contains(&id.to_string()), "{id}");
    }
}

/// No row opens what the app list already has (music, calendar and home
/// have launcher entries).
#[test]
fn no_row_duplicates_an_app() {
    let all = ids(&Config::default(), ALL, PowerAvail::default());
    for id in ["media", "music", "calendar", "home", "weather"] {
        assert!(!all.contains(&id.to_string()), "{id}");
    }
}

#[test]
fn power_rows_in_order_and_by_availability() {
    let cfg = Config::default();
    let rows = registry::build(&cfg, Features::default(), PowerAvail::default());
    let power: Vec<&str> = rows
        .iter()
        .filter(|c| c.section == "power")
        .map(|c| c.id.as_str())
        .collect();
    assert_eq!(
        power,
        [
            "power.lock",
            "power.suspend",
            "power.logout",
            "power.reboot",
            "power.shutdown"
        ]
    );
    let yes = PowerAvail {
        hibernate: true,
        firmware: true,
    };
    let rows = registry::build(&cfg, Features::default(), yes);
    assert!(rows.iter().any(|c| c.id == "power.hibernate"));
    assert!(rows.iter().any(|c| c.id == "power.firmware"));
    // Power rows come after Spectra's.
    let first_power = rows.iter().position(|c| c.section == "power").unwrap();
    assert!(rows[..first_power].iter().all(|c| c.section == "spectra"));
}

#[test]
fn guard_and_kind() {
    let rows = registry::build(&Config::default(), ALL, PowerAvail::default());
    let get = |id: &str| rows.iter().find(|c| c.id == id).unwrap();
    assert!(!get("power.lock").guarded);
    assert!(!get("power.suspend").guarded);
    assert!(get("power.shutdown").guarded);
    assert!(get("power.reboot").guarded);
    assert!(get("power.logout").guarded);
    // Lock and log out are the shell's, the rest the daemon's.
    assert_eq!(get("power.lock").kind, LauncherCommandKind::Shell);
    assert_eq!(get("power.logout").kind, LauncherCommandKind::Shell);
    assert_eq!(get("power.shutdown").kind, LauncherCommandKind::Run);
    assert_eq!(get("dnd").kind, LauncherCommandKind::Shell);
}

#[test]
fn config_reorders_hides_and_overrides() {
    let cfg: Config = toml::from_str(
        r#"
[power]
actions = ["shutdown", "lock"]
confirm = []
countdown_s = 3
[power.commands]
lock = ["loginctl", "lock-session"]
shutdown = ["my-poweroff"]
"#,
    )
    .unwrap();
    cfg.validate().unwrap();
    let rows = registry::build(&cfg, Features::default(), PowerAvail::default());
    let power: Vec<_> = rows.iter().filter(|c| c.section == "power").collect();
    assert_eq!(power[0].id, "power.shutdown");
    assert_eq!(power[1].id, "power.lock");
    assert_eq!(power.len(), 2);
    assert!(!power[0].guarded);
    // An own lock command makes it the daemon's.
    assert_eq!(power[1].kind, LauncherCommandKind::Run);
    let a = PowerAvail::default();
    assert_eq!(argv(&cfg, a, "power.shutdown").unwrap(), ["my-poweroff"]);
    assert_eq!(
        argv(&cfg, a, "power.lock").unwrap(),
        ["loginctl", "lock-session"]
    );
    // Not listed: nothing runs.
    assert_eq!(argv(&cfg, a, "power.reboot"), None);
}

#[test]
fn default_argv() {
    let cfg = Config::default();
    let no = PowerAvail::default();
    assert_eq!(
        argv(&cfg, no, "power.suspend").unwrap(),
        ["systemctl", "suspend"]
    );
    assert_eq!(
        argv(&cfg, no, "power.shutdown").unwrap(),
        ["systemctl", "poweroff"]
    );
    assert_eq!(
        argv(&cfg, no, "power.reboot").unwrap(),
        ["systemctl", "reboot"]
    );
    // Shell rows and unavailable ones run nothing here.
    assert_eq!(argv(&cfg, no, "power.lock"), None);
    assert_eq!(argv(&cfg, no, "power.logout"), None);
    assert_eq!(argv(&cfg, no, "power.hibernate"), None);
    let yes = PowerAvail {
        hibernate: true,
        firmware: true,
    };
    assert_eq!(
        argv(&cfg, yes, "power.hibernate").unwrap(),
        ["systemctl", "hibernate"]
    );
    assert_eq!(
        argv(&cfg, yes, "power.firmware").unwrap(),
        ["systemctl", "reboot", "--firmware-setup"]
    );
    assert_eq!(argv(&cfg, no, "dnd"), None);
    assert_eq!(argv(&cfg, no, "nonsense"), None);
    assert_eq!(argv(&cfg, no, "power.nonsense"), None);
}

#[test]
fn custom_commands() {
    let cfg: Config = toml::from_str(
        r#"
[[commands]]
name = "Restart Spectra"
command = ["systemctl", "--user", "restart", "spectra"]
dangerous = true

[[commands]]
name = "Colour picker"
icon = "colorize"
description = "Pick a colour"
command = ["hyprpicker", "-a"]
"#,
    )
    .unwrap();
    cfg.validate().unwrap();
    let rows = registry::build(&cfg, Features::default(), PowerAvail::default());
    let custom: Vec<_> = rows.iter().filter(|c| c.section == "custom").collect();
    assert_eq!(custom.len(), 2);
    assert_eq!(custom[0].id, "custom.0");
    assert!(custom[0].guarded);
    assert_eq!(custom[0].icon, "terminal");
    assert_eq!(custom[1].icon, "colorize");
    assert_eq!(custom[1].kind, LauncherCommandKind::Run);
    let a = PowerAvail::default();
    assert_eq!(argv(&cfg, a, "custom.1").unwrap(), ["hyprpicker", "-a"]);
    assert_eq!(argv(&cfg, a, "custom.2"), None);
    assert_eq!(argv(&cfg, a, "custom.x"), None);
}

fn words(w: &[&str]) -> Vec<String> {
    w.iter().map(|s| s.to_string()).collect()
}

#[test]
fn a_leading_tilde_is_the_home() {
    let got = home_words(
        words(&["~/bin/x", "~", "~/", "a~/b", "~user/x", "--f=~/y", "~x"]),
        Some("/home/u"),
    );
    assert_eq!(
        got,
        [
            "/home/u/bin/x",
            "/home/u",
            "/home/u/",
            "a~/b",
            "~user/x",
            "--f=~/y",
            "~x"
        ]
    );
    // No home known: left as typed.
    assert_eq!(home_words(words(&["~/x"]), None), ["~/x"]);
    assert_eq!(home_words(words(&["~/x"]), Some("")), ["~/x"]);
}

#[test]
fn rows_and_power_commands_run_from_the_home() {
    let cfg: Config = toml::from_str(
        r#"
[[commands]]
name = "Mine"
command = ["~/bin/mine", "~/notes"]

[power.commands]
shutdown = ["~/bin/off"]
"#,
    )
    .unwrap();
    cfg.validate().unwrap();
    let Ok(h) = std::env::var("HOME") else { return };
    let a = PowerAvail::default();
    assert_eq!(
        argv(&cfg, a, "custom.0").unwrap(),
        [format!("{h}/bin/mine"), format!("{h}/notes")]
    );
    assert_eq!(
        argv(&cfg, a, "power.shutdown").unwrap(),
        [format!("{h}/bin/off")]
    );
    assert_eq!(
        crate::action::argv(&cfg, a, PowerAction::Shutdown).unwrap(),
        [format!("{h}/bin/off")]
    );
}

#[test]
fn bad_configs() {
    let bad = |s: &str| {
        let c: Result<Config, _> = toml::from_str(s);
        match c {
            Ok(c) => c.validate().is_err(),
            Err(_) => true,
        }
    };
    assert!(bad("prefix = \"\""));
    assert!(bad("prefix = \"a\""));
    assert!(bad("prefix = \"=\""));
    assert!(bad("prefix = \">>>>\""));
    assert!(!bad("prefix = \"/\""));
    assert!(bad("[power]\ncountdown_s = 0"));
    assert!(bad("[power]\ncountdown_s = 31"));
    assert!(bad("[power]\nactions = [\"lock\", \"lock\"]"));
    assert!(bad("[power]\nactions = [\"sleep\"]"));
    assert!(bad("[power.commands]\nshutdown = []"));
    assert!(bad("[power.commands]\nnap = [\"x\"]"));
    assert!(bad("[[commands]]\nname = \"\"\ncommand = [\"x\"]"));
    assert!(bad("[[commands]]\nname = \"x\"\ncommand = []"));
    assert!(bad(
        "[[commands]]\nname = \"x\"\ncommand = [\"x\"]\nicn = \"y\""
    ));
}

#[test]
fn power_ids_round_trip() {
    for a in PowerAction::all() {
        assert_eq!(PowerAction::from_id(&a.id()), Some(a));
    }
}

/// Settings and each of its pages but Fingerprints (178).
#[test]
fn settings_rows() {
    let none = ids(
        &Config::default(),
        Features::default(),
        PowerAvail::default(),
    );
    for id in [
        "settings",
        "settings.wifi",
        "settings.bluetooth",
        "settings.devices",
        "settings.accounts",
        "settings.plugins",
    ] {
        assert!(none.contains(&id.to_string()), "{id}");
    }
    assert!(!none.iter().any(|i| i == "settings.fingerprints"));
    assert!(!none.iter().any(|i| i == "settings.about"));
    // Fingerprints are reached only inside Settings (178).
    let all = ids(&Config::default(), ALL, PowerAvail::default());
    assert!(!all.iter().any(|i| i.contains("fingerprint")));
}

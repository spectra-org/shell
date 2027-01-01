//! The command line parses as before.

use std::path::PathBuf;

use clap::Parser;

use super::brightness::BrightnessCmd;
use super::game::GameCmd;
use super::notifications::DndArg;
use super::wallpaper::WallpaperCmd;
use super::*;

#[test]
fn calendar_passes_everything_on() {
    let a = Args::try_parse_from(["spectra", "calendar", "show", "work", "--account", "cloud"])
        .unwrap();
    assert!(
        matches!(a.cmd, Cmd::Calendar { ref args } if args == &["show", "work", "--account", "cloud"])
    );
    let a =
        Args::try_parse_from(["spectra", "calendar", "login", "https://c", "--name", "w"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Calendar { ref args } if args.len() == 4));
    let a = Args::try_parse_from(["spectra", "calendar"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Calendar { ref args } if args.is_empty()));
}

#[test]
fn home_passes_everything_on() {
    let a = Args::try_parse_from(["spectra", "home", "login", "https://h", "--token"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Home { ref args } if args == &["login", "https://h", "--token"]));
}

#[test]
fn music_passes_everything_on() {
    let a = Args::try_parse_from(["spectra", "music", "login", "https://m", "--proxy", "basic"])
        .unwrap();
    assert!(
        matches!(a.cmd, Cmd::Music { ref args } if args == &["login", "https://m", "--proxy", "basic"])
    );
    let a = Args::try_parse_from(["spectra", "music"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Music { ref args } if args.is_empty()));
    assert!(Args::try_parse_from(["spectra", "player"]).is_err());
}

#[test]
fn delete_parses() {
    let a = Args::try_parse_from(["spectra", "delete", "7"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Delete { id: 7 }));
    assert!(Args::try_parse_from(["spectra", "delete", "x"]).is_err());
    assert!(Args::try_parse_from(["spectra", "delete"]).is_err());
}

#[test]
fn record_args_parse() {
    let a = Args::try_parse_from(["spectra", "record"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Record {
            region: false,
            sound: false,
            clipboard: false,
            pause: false
        }
    ));
    let a =
        Args::try_parse_from(["spectra", "record", "--region", "--sound", "--clipboard"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Record {
            region: true,
            sound: true,
            clipboard: true,
            pause: false
        }
    ));
    let a = Args::try_parse_from(["spectra", "record", "--pause"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Record { pause: true, .. }));
}

#[test]
fn record_pause_conflicts() {
    for other in ["--region", "--sound", "--clipboard"] {
        assert!(Args::try_parse_from(["spectra", "record", "--pause", other]).is_err());
    }
}

#[test]
fn lock_args_parse() {
    let a = Args::try_parse_from(["spectra", "lock"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Lock { wait: false }));
    let a = Args::try_parse_from(["spectra", "lock", "--wait"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Lock { wait: true }));
    assert!(Args::try_parse_from(["spectra", "lock", "x"]).is_err());
}

#[test]
fn dnd_args_parse() {
    let a = Args::try_parse_from(["spectra", "dnd"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Dnd { set: None }));
    for (word, want) in [
        ("on", DndArg::On),
        ("off", DndArg::Off),
        ("toggle", DndArg::Toggle),
    ] {
        let a = Args::try_parse_from(["spectra", "dnd", word]).unwrap();
        assert!(matches!(a.cmd, Cmd::Dnd { set: Some(s) } if s == want));
    }
    assert!(Args::try_parse_from(["spectra", "dnd", "maybe"]).is_err());
}

#[test]
fn brightness_args_parse() {
    let a = Args::try_parse_from(["spectra", "brightness", "up"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Brightness {
            cmd: BrightnessCmd::Up { monitor: None }
        }
    ));
    let a = Args::try_parse_from(["spectra", "brightness", "down"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Brightness {
            cmd: BrightnessCmd::Down { monitor: None }
        }
    ));
    let a = Args::try_parse_from(["spectra", "brightness", "set", "40"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Brightness {
            cmd: BrightnessCmd::Set {
                value: 40,
                monitor: None
            }
        }
    ));
    let a =
        Args::try_parse_from(["spectra", "brightness", "set", "40", "--monitor", "DP-1"]).unwrap();
    match a.cmd {
        Cmd::Brightness {
            cmd: BrightnessCmd::Set { value, monitor },
        } => {
            assert_eq!(value, 40);
            assert_eq!(monitor.as_deref(), Some("DP-1"));
        }
        _ => panic!("wrong parse"),
    }
    assert!(Args::try_parse_from(["spectra", "brightness", "set", "101"]).is_err());
    assert!(Args::try_parse_from(["spectra", "brightness", "set"]).is_err());
}

#[test]
fn game_args_parse() {
    let a = Args::try_parse_from(["spectra", "game"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Game { cmd: None }));
    let a = Args::try_parse_from(["spectra", "game", "mark", "3", "Vintagestory"]).unwrap();
    match a.cmd {
        Cmd::Game {
            cmd: Some(GameCmd::Mark { targets }),
        } => assert_eq!(targets, vec!["3", "Vintagestory"]),
        _ => panic!("wrong parse"),
    }
    for sub in ["mark", "unmark", "reset", "why"] {
        assert!(
            Args::try_parse_from(["spectra", "game", sub]).is_err(),
            "{sub}"
        );
    }
    let a = Args::try_parse_from(["spectra", "game", "windows", "--json"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Game {
            cmd: Some(GameCmd::Windows { json: true })
        }
    ));
    let a = Args::try_parse_from(["spectra", "game", "marks"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Game {
            cmd: Some(GameCmd::Marks { json: false })
        }
    ));
    let a = Args::try_parse_from(["spectra", "game", "why", "steam"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Game {
            cmd: Some(GameCmd::Why { .. })
        }
    ));
    let a = Args::try_parse_from(["spectra", "game", "status"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Game {
            cmd: Some(GameCmd::Status)
        }
    ));
}

#[test]
fn wallpaper_args_parse() {
    let a = Args::try_parse_from(["spectra", "wallpaper"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Wallpaper { cmd: None }));
    let a = Args::try_parse_from(["spectra", "wallpaper", "set", "x.jpg", "--monitor", "comms"])
        .unwrap();
    match a.cmd {
        Cmd::Wallpaper {
            cmd: Some(WallpaperCmd::Set { path, monitor, set }),
        } => {
            assert_eq!(path, Some(PathBuf::from("x.jpg")));
            assert_eq!(monitor.as_deref(), Some("comms"));
            assert_eq!(set, None);
        }
        _ => panic!("wrong parse"),
    }
    let a = Args::try_parse_from(["spectra", "wallpaper", "set", "--set", "Fog"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Wallpaper {
            cmd: Some(WallpaperCmd::Set {
                path: None,
                set: Some(_),
                ..
            })
        }
    ));
    assert!(
        Args::try_parse_from(["spectra", "wallpaper", "set", "x.jpg", "--set", "Fog"]).is_err()
    );
    for args in [
        &["sets"][..],
        &["sets", "list", "--json"],
        &["sets", "save", "Evening", "--seed", "all"],
        &["sets", "delete", "Evening"],
        &["sets", "next"],
        &["sets", "previous"],
        &["sets", "random"],
    ] {
        let mut v = vec!["spectra", "wallpaper"];
        v.extend_from_slice(args);
        assert!(Args::try_parse_from(&v).is_ok(), "{v:?}");
    }
    assert!(Args::try_parse_from(["spectra", "wallpaper", "sets", "save"]).is_err());
    let a = Args::try_parse_from(["spectra", "wallpaper", "random"]).unwrap();
    assert!(matches!(
        a.cmd,
        Cmd::Wallpaper {
            cmd: Some(WallpaperCmd::Random)
        }
    ));
    assert!(Args::try_parse_from(["spectra", "wallpaper", "set"]).is_err());
}

#[test]
fn settings_takes_a_known_page() {
    let a = Args::try_parse_from(["spectra", "settings", "wifi"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Settings { page: Some(ref p) } if p == "wifi"));
    let a = Args::try_parse_from(["spectra", "settings"]).unwrap();
    assert!(matches!(a.cmd, Cmd::Settings { page: None }));
    assert!(Args::try_parse_from(["spectra", "settings", "nope"]).is_err());
}

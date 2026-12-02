//! `[privacy.share]` and the per-share override (130).

use serde_json::json;
use spectra_core::bus::Event;
use spectra_core::model::Sharing;
use spectra_core::protocol::PrivacyOp;
use spectra_core::rt::time::Instant;

use super::*;
use crate::testkit::compiled;

fn engine(toml: &str) -> Engine {
    let c = compiled(toml);
    assert_eq!(c.warnings, Vec::<String>::new());
    Engine::new(c, Box::new(|| Local::at(Weekday::Mon, 600)))
}

fn share(window: bool) -> Event {
    Event::SharingChanged(Some(Sharing {
        window,
        monitors: if window { vec![] } else { vec!["DP-1".into()] },
        ..Default::default()
    }))
}

fn ask(e: &mut Engine, op: PrivacyOp, items: &[&str]) -> (Vec<Out>, Value) {
    let out = e.on_event(
        &Event::PrivacyRequest {
            id: 7,
            op,
            items: items.iter().map(|s| s.to_string()).collect(),
            source: "cli".into(),
        },
        Instant::now(),
    );
    let reply = out
        .iter()
        .find_map(|o| match o {
            Out::Publish(Event::PrivacyReply { id: 7, reply }) => Some((**reply).clone()),
            _ => None,
        })
        .expect("a reply");
    (out, reply)
}

fn setting(e: &Engine, key: &str) -> Value {
    e.resolved()[key].0.clone()
}

fn item<'a>(r: &'a Value, name: &str) -> &'a Value {
    r["share_privacy"]["items"]
        .as_array()
        .unwrap()
        .iter()
        .find(|i| i["name"] == name)
        .unwrap()
}

#[test]
fn by_default_a_share_hides_what_it_did() {
    let c = compiled("");
    assert!(c.privacy.is_empty(), "{:?}", c.privacy);
    let s = c.share.as_ref().unwrap();
    assert!(s.items.iter().all(|d| d.config), "all hidden by config");
    let live: Vec<_> = s
        .items
        .iter()
        .filter(|d| d.live)
        .map(|d| d.item.name())
        .collect();
    assert_eq!(live, ["notifications", "music", "calendar", "wallpaper"]);
    let names: Vec<_> = c.modes.iter().map(|m| m.mode.name()).collect();
    assert!(
        !names.contains(&"share-window"),
        "only when relaxed: {names:?}"
    );
}

#[test]
fn leaving_an_item_out_is_a_privacy_warning_and_modes_still_win() {
    let c = compiled(
        "[privacy.share]\nhide = [\"notifications\", \"calendar\", \"wallpaper\", \"lock\", \"passwords\"]",
    );
    let p = c.privacy.join("\n");
    assert!(p.contains("[privacy.share] hide leaves out music"), "{p}");
    assert!(
        !p.contains("modes.privacy sets privacy.music"),
        "said once: {p}"
    );
    let privacy = c.modes.iter().find(|m| m.mode.name() == "privacy").unwrap();
    assert!(!privacy.def.set.contains_key("privacy.music"));
    let music = |c: &Compiled| {
        c.share
            .as_ref()
            .unwrap()
            .items
            .iter()
            .find(|d| d.item.name() == "music")
            .unwrap()
            .config
    };
    assert!(!music(&c));
    let c =
        compiled("[privacy.share]\nhide = []\n[modes.privacy]\nset = { \"privacy.music\" = true }");
    assert!(music(&c), "a [modes.privacy] key wins key by key");
}

#[test]
fn an_override_needs_a_confirmed_share() {
    let mut e = engine("");
    e.start(Instant::now());
    let (_, r) = ask(&mut e, PrivacyOp::Show, &["music"]);
    assert_eq!(r["ok"], false);
    assert!(r["error"].as_str().unwrap().contains("no share"), "{r}");
    // The first moment: held, not yet sharing.
    e.on_event(&Event::ShareHold(true), Instant::now());
    let (_, r) = ask(&mut e, PrivacyOp::Show, &["music"]);
    assert!(r["error"].as_str().unwrap().contains("hold"), "{r}");
    assert_eq!(r["share_privacy"]["held"], true);
    assert_eq!(setting(&e, "privacy.music"), json!(true));
}

#[test]
fn a_share_shows_an_item_for_itself_until_it_ends() {
    let mut e = engine("");
    e.start(Instant::now());
    e.on_event(&Event::ShareHold(true), Instant::now());
    e.on_event(&share(false), Instant::now());
    let (out, r) = ask(&mut e, PrivacyOp::Show, &["music"]);
    assert_eq!(r["ok"], true, "{r}");
    assert_eq!(setting(&e, "privacy.music"), json!(false));
    assert!(out.iter().any(
        |o| matches!(o, Out::Publish(Event::Settings { feature, .. }) if feature == "privacy")
    ));
    let m = item(&r, "music");
    assert_eq!(
        (m["hidden"].clone(), m["source"].clone(), m["by"].clone()),
        (json!(false), json!("override"), json!("cli"))
    );
    assert_eq!(r["share_privacy"]["changed"], true);
    assert_eq!(r["share_privacy"]["shown"], true);
    // explain names the override and its time.
    let x = e.explain();
    let ov = x["modes"]
        .as_array()
        .unwrap()
        .iter()
        .find(|m| m["name"] == "share-override")
        .unwrap();
    assert!(
        ov["set"][0]["source"]
            .as_str()
            .unwrap()
            .starts_with("override (cli, "),
        "{ov}"
    );
    assert_eq!(x["settings"]["privacy.music"]["by"], "share-override");
    // Locked items are refused; nothing changes.
    let (_, r) = ask(&mut e, PrivacyOp::Show, &["passwords"]);
    assert!(
        r["error"].as_str().unwrap().contains("set in config"),
        "{r}"
    );
    assert_eq!(setting(&e, "privacy.vault"), json!(true));
    // Hiding it again is config again, not an override.
    let (_, r) = ask(&mut e, PrivacyOp::Hide, &["music"]);
    assert_eq!(item(&r, "music")["source"], "config");
    assert_eq!(r["share_privacy"]["changed"], false);
    // all: every live item, never the locked ones.
    let (_, r) = ask(&mut e, PrivacyOp::Show, &["all"]);
    assert_eq!(setting(&e, "notifications.dnd"), json!(false));
    assert_eq!(setting(&e, "privacy.share_wallpaper"), json!(false));
    assert_eq!(item(&r, "lock")["hidden"], true);
    let (_, r) = ask(&mut e, PrivacyOp::Reset, &[]);
    assert_eq!(r["share_privacy"]["changed"], false);
    assert_eq!(setting(&e, "privacy.calendar"), json!(true));
    // The share ends: the override is gone, the next share starts from config.
    ask(&mut e, PrivacyOp::Show, &["music"]);
    e.on_event(&Event::SharingChanged(None), Instant::now());
    e.on_event(&Event::ShareHold(false), Instant::now());
    e.on_event(&Event::ShareHold(true), Instant::now());
    e.on_event(&share(false), Instant::now());
    assert_eq!(setting(&e, "privacy.music"), json!(true));
    let (_, r) = ask(&mut e, PrivacyOp::Status, &[]);
    assert_eq!(r["share_privacy"]["changed"], false);
}

#[test]
fn a_relaxed_window_share_hides_only_hide_for_window() {
    let mut e = engine("[privacy.share]\nwindow_shares = \"relaxed\"");
    e.start(Instant::now());
    e.on_event(&Event::ShareHold(true), Instant::now());
    e.on_event(&share(true), Instant::now());
    assert_eq!(setting(&e, "privacy.music"), json!(false));
    assert_eq!(setting(&e, "privacy.vault"), json!(true));
    let (_, r) = ask(&mut e, PrivacyOp::Status, &[]);
    assert_eq!(item(&r, "music")["source"], "window");
    // A hide for this share wins over the window rule.
    let (_, r) = ask(&mut e, PrivacyOp::Hide, &["music"]);
    assert_eq!(item(&r, "music")["source"], "override");
    assert_eq!(setting(&e, "privacy.music"), json!(true));
    // A screen share hides everything again.
    e.on_event(&share(false), Instant::now());
    assert_eq!(setting(&e, "privacy.calendar"), json!(true));
    let p = compiled("[privacy.share]\nwindow_shares = \"relaxed\"")
        .privacy
        .join("\n");
    assert!(
        p.contains("window-only share shows notifications, music, calendar, wallpaper, lock"),
        "{p}"
    );
}

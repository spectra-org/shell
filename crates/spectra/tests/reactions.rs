//! Today's reactions (the gaming, sharing and locked modes and what they
//! hold), through the daemon's own reactions feature: written before the
//! modes became rules (127), so they must keep passing.

use std::time::Duration;

use spectra::config::Config;
use spectra_core::bus::{Bus, Event};
use spectra_core::feature::{Ctx, Dirs, Feature};
use spectra_core::model::{Game, IdleStage, Manual, Mode, Sharing};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::time::timeout;

fn cfg(toml: &str) -> Config {
    toml::from_str(toml).unwrap()
}

/// The daemon's features of `cfg` named `only` (plus the modes), on a new bus.
fn start(cfg: Config, only: &[&str]) -> (Bus, Receiver<Event>) {
    let bus = Bus::new();
    let rx = bus.subscribe();
    let ctx = Ctx {
        bus: bus.clone(),
        dirs: Dirs::default(),
        first: true,
    };
    let fs: Vec<Box<dyn Feature>> = spectra::features::list(cfg).unwrap();
    for f in fs {
        if !["modes", "rules"].contains(&f.name()) && !only.contains(&f.name()) {
            continue;
        }
        for t in f.start(&ctx).unwrap() {
            spectra_core::rt::spawn(t);
        }
    }
    (bus, rx)
}

async fn next_modes(rx: &mut Receiver<Event>) -> Option<Vec<Mode>> {
    timeout(Duration::from_millis(300), async {
        loop {
            if let Event::ModesChanged(m) = rx.recv().await.unwrap() {
                return m;
            }
        }
    })
    .await
    .ok()
}

fn game() -> Event {
    Event::GameChanged(Some(Game {
        class: "steam_app_1".into(),
        monitor: "DP-1".into(),
    }))
}

fn sharing() -> Event {
    Event::SharingChanged(Some(Sharing {
        monitors: vec!["DP-1".into()],
        ..Default::default()
    }))
}

fn manual(mode: Mode, setting: Manual) -> Event {
    Event::Client(ClientMsg::Mode { mode, setting })
}

#[spectra_core::rt::test]
async fn gaming_follows_the_game_and_the_hand() {
    let (bus, mut rx) = start(Config::default(), &[]);
    bus.publish(game());
    assert_eq!(next_modes(&mut rx).await, Some(vec![Mode::Gaming]));
    bus.publish(game());
    bus.publish(manual(Mode::Gaming, Manual::Off));
    assert_eq!(next_modes(&mut rx).await, Some(vec![]), "one change only");
    bus.publish(manual(Mode::Gaming, Manual::Auto));
    assert_eq!(next_modes(&mut rx).await, Some(vec![Mode::Gaming]));
    bus.publish(Event::GameChanged(None));
    assert_eq!(next_modes(&mut rx).await, Some(vec![]));
}

#[spectra_core::rt::test]
async fn sharing_follows_the_share_and_the_hand() {
    let (bus, mut rx) = start(Config::default(), &[]);
    bus.publish(sharing());
    assert_eq!(next_modes(&mut rx).await, Some(vec![Mode::Sharing]));
    bus.publish(game());
    assert_eq!(
        next_modes(&mut rx).await,
        Some(vec![Mode::Gaming, Mode::Sharing])
    );
    bus.publish(manual(Mode::Sharing, Manual::Off));
    assert_eq!(next_modes(&mut rx).await, Some(vec![Mode::Gaming]));
    bus.publish(Event::GameChanged(None));
    bus.publish(manual(Mode::Sharing, Manual::On));
    assert_eq!(next_modes(&mut rx).await, Some(vec![]));
    assert_eq!(next_modes(&mut rx).await, Some(vec![Mode::Sharing]));
    bus.publish(Event::SharingChanged(None));
    assert_eq!(next_modes(&mut rx).await, None, "on by hand stays on");
}

#[spectra_core::rt::test]
async fn locked_follows_the_report_only() {
    let (bus, mut rx) = start(Config::default(), &[]);
    bus.publish(Event::LockChanged(true));
    assert_eq!(next_modes(&mut rx).await, Some(vec![Mode::Locked]));
    bus.publish(manual(Mode::Locked, Manual::Off));
    assert_eq!(next_modes(&mut rx).await, None, "requests are ignored");
    bus.publish(Event::LockChanged(false));
    assert_eq!(next_modes(&mut rx).await, Some(vec![]));
}

async fn lock_requested(rx: &mut Receiver<Event>) -> bool {
    timeout(Duration::from_millis(300), async {
        loop {
            if let Event::LockRequest = rx.recv().await.unwrap() {
                return;
            }
        }
    })
    .await
    .is_ok()
}

fn idle_now(bus: &Bus) {
    bus.publish(Event::Client(ClientMsg::Idle {
        stage: IdleStage::Lock,
        idle: true,
    }));
}

#[spectra_core::rt::test]
async fn idle_holds_while_an_except_mode_is_on() {
    let c = cfg("[idle]\nmode = \"context\"");

    let (bus, mut rx) = start(c, &["idle"]);
    bus.publish(game());
    assert_eq!(next_modes(&mut rx).await, Some(vec![Mode::Gaming]));
    idle_now(&bus);
    assert!(!lock_requested(&mut rx).await, "gaming holds idle");
    bus.publish(Event::GameChanged(None));
    assert!(lock_requested(&mut rx).await, "the hold ends: lock at once");
}

#[spectra_core::rt::test]
async fn idle_except_modes_from_config() {
    let c = cfg("[idle]\nmode = \"context\"\nexcept_modes = [\"sharing\"]");
    let (bus, mut rx) = start(c, &["idle"]);
    bus.publish(sharing());
    assert_eq!(next_modes(&mut rx).await, Some(vec![Mode::Sharing]));
    idle_now(&bus);
    assert!(!lock_requested(&mut rx).await, "sharing holds idle");
    bus.publish(Event::SharingChanged(None));
    bus.publish(game());
    assert!(lock_requested(&mut rx).await, "gaming is no exception here");
}

#[spectra_core::rt::test]
async fn a_user_mode_holds_idle_and_fires_its_rules() {
    let c = cfg(r#"
[idle]
mode = "context"
except_modes = []
[modes.meeting]
set = { "idle.hold" = true }
[[rules]]
name = "hello"
on = { "mode.start" = "meeting" }
then = [{ run = { program = "true", wait = true } }, { notify = { title = "Meeting" } }]
"#);
    let (bus, mut rx) = start(c, &["idle"]);
    let meeting = Mode::parse("meeting").unwrap();
    bus.publish(manual(meeting.clone(), Manual::On));
    assert_eq!(next_modes(&mut rx).await, Some(vec![meeting.clone()]));
    let notice = timeout(Duration::from_secs(2), async {
        loop {
            if let Event::Notice { summary, .. } = rx.recv().await.unwrap() {
                return summary;
            }
        }
    })
    .await;
    assert_eq!(notice.as_deref(), Ok("Meeting"), "after `run` ended");
    idle_now(&bus);
    assert!(!lock_requested(&mut rx).await, "meeting holds idle");
    bus.publish(manual(meeting, Manual::Off));
    assert!(lock_requested(&mut rx).await);
}

/// The next part `T` for which `want` holds, within 300 ms.
async fn part<T: spectra_core::slice::Part + Clone>(
    rx: &mut Receiver<Event>,
    want: impl Fn(&T) -> bool,
) -> Option<T> {
    timeout(Duration::from_millis(300), async {
        loop {
            if let Some(p) = rx.recv().await.unwrap().part::<T>()
                && want(p)
            {
                return p.clone();
            }
        }
    })
    .await
    .ok()
}

#[spectra_core::rt::test]
async fn media_pauses_while_locked_and_hides_by_mode() {
    use spectra_core::model::MediaInfo;
    let c = cfg("[media]\npause_on_lock = true\n[media.modes]\nsharing = \"hidden\"");
    let (bus, mut rx) = start(c, &["media"]);
    bus.publish(Event::LockChanged(true));
    assert!(part::<MediaInfo>(&mut rx, |m| m.pause).await.is_some());
    bus.publish(Event::LockChanged(false));
    assert!(part::<MediaInfo>(&mut rx, |m| !m.pause).await.is_some());
    bus.publish(sharing());
    assert!(part::<MediaInfo>(&mut rx, |m| m.hidden).await.is_some());
    bus.publish(Event::SharingChanged(None));
    assert!(part::<MediaInfo>(&mut rx, |m| !m.hidden).await.is_some());
}

#[spectra_core::rt::test]
async fn media_does_not_pause_without_the_key() {
    use spectra_core::model::MediaInfo;
    let (bus, mut rx) = start(Config::default(), &["media"]);
    bus.publish(Event::LockChanged(true));
    assert!(part::<MediaInfo>(&mut rx, |m| m.pause).await.is_none());
}

#[spectra_core::rt::test]
async fn osd_hides_while_gaming_when_configured() {
    use spectra_core::model::OsdInfo;
    let c = cfg("[osd.modes]\ngaming = \"hidden\"");
    let (bus, mut rx) = start(c, &["osd"]);
    bus.publish(game());
    assert!(part::<OsdInfo>(&mut rx, |o| o.hidden).await.is_some());
    bus.publish(Event::GameChanged(None));
    assert!(part::<OsdInfo>(&mut rx, |o| !o.hidden).await.is_some());
}

fn on(s: &spectra_rules::SettingsInfo, key: &str) -> bool {
    s.0.get(key) == Some(&serde_json::Value::Bool(true))
}

/// The hold is privacy before the sharing mode exists; privacy ends only
/// when the hold and the mode are both over (as ShareHold || sharing did).
#[spectra_core::rt::test]
async fn share_privacy_holds_from_the_first_moment() {
    use spectra_rules::SettingsInfo;
    let (bus, mut rx) = start(Config::default(), &[]);
    bus.publish(Event::ShareHold(true));
    let s = part::<SettingsInfo>(&mut rx, |s| on(s, "privacy.notifications"))
        .await
        .expect("held at once");
    for k in [
        "privacy.lock",
        "privacy.wallpaper",
        "notifications.dnd",
        "privacy.music",
        "privacy.calendar",
        "privacy.polkit",
    ] {
        assert!(on(&s, k), "{k}");
    }
    assert!(
        !on(&s, "privacy.vault"),
        "the vault follows the sharing mode"
    );
    assert!(!on(&s, "theme.hold"), "the theme follows the sharing mode");
    bus.publish(sharing());
    assert_eq!(
        next_modes(&mut rx).await,
        Some(vec![Mode::Sharing]),
        "privacy is not listed"
    );
    bus.publish(Event::ShareHold(false));
    bus.publish(Event::SharingChanged(None));
    let s = part::<SettingsInfo>(&mut rx, |s| !on(s, "privacy.notifications"))
        .await
        .expect("both over");
    assert!(!on(&s, "privacy.vault") && !on(&s, "theme.hold"));
}

#[spectra_core::rt::test]
async fn by_hand_sharing_hides_too() {
    use spectra_rules::SettingsInfo;
    let (bus, mut rx) = start(Config::default(), &[]);
    bus.publish(manual(Mode::Sharing, Manual::On));
    let s = part::<SettingsInfo>(&mut rx, |s| on(s, "privacy.notifications"))
        .await
        .unwrap();
    assert!(on(&s, "privacy.share_wallpaper") && on(&s, "privacy.vault"));
    assert!(
        !on(&s, "theme.hold"),
        "a share holds only the safe wallpaper's colours (follow.rs), not the theme"
    );
}

/// [privacy.share] (130): what a share hides is one list; a share can
/// show a live item for itself, never before it is confirmed.
#[spectra_core::rt::test]
async fn the_share_list_and_its_override() {
    use spectra_core::protocol::PrivacyOp;
    use spectra_rules::SettingsInfo;
    use spectra_rules::engine::SharePrivacyInfo;
    let c = cfg(
        "[privacy.share]\nhide = [\"notifications\", \"music\", \"wallpaper\", \"lock\", \"passwords\"]",
    );
    let (bus, mut rx) = start(c, &[]);
    bus.publish(Event::ShareHold(true));
    let s = part::<SettingsInfo>(&mut rx, |s| on(s, "privacy.notifications"))
        .await
        .unwrap();
    assert!(!on(&s, "privacy.calendar"), "left out of hide");
    bus.publish(sharing());
    part::<SharePrivacyInfo>(&mut rx, |p| p.active)
        .await
        .unwrap();
    bus.publish(Event::PrivacyRequest {
        id: 1,
        op: PrivacyOp::Show,
        items: vec!["music".into()],
        source: "card".into(),
    });
    let p = part::<SharePrivacyInfo>(&mut rx, |p| p.changed)
        .await
        .unwrap();
    let music = p.items.iter().find(|i| i.name == "music").unwrap();
    assert!(!music.hidden && music.by.as_deref() == Some("card"));
    bus.publish(Event::SharingChanged(None));
    let p = part::<SharePrivacyInfo>(&mut rx, |p| !p.active)
        .await
        .unwrap();
    assert!(!p.changed, "cleared with the share");
}

#[spectra_core::rt::test]
async fn a_rule_pauses_the_players() {
    use spectra_core::model::MediaRequest;
    let c = cfg(r#"
[[rules]]
name = "pause"
on = "daemon.start"
then = [{ "media.pause" = {} }]
"#);
    let (_bus, mut rx) = start(c, &["media"]);
    let r = part::<MediaRequest>(&mut rx, |r| r.id == 1).await.unwrap();
    assert_eq!(r.action, "pause");
}

fn capture(apps: &[&str], started: &[&str]) -> Event {
    let v = |l: &[&str]| l.iter().map(|s| s.to_string()).collect();
    Event::AudioCapture {
        apps: v(apps),
        started: v(started),
    }
}

/// The docs/examples meeting mode: a call in a voice app, or a meeting app
/// in focus.
#[spectra_core::rt::test]
async fn a_meeting_mode_follows_calls_and_focus() {
    let c = cfg(r#"
[modes.meeting]
active_while = { any = [{ "audio.capture" = { app = ["vesktop", "discord"] } }, { "focus.class" = "zoom" }] }
set = { "idle.hold" = true }
"#);
    let (bus, mut rx) = start(c, &[]);
    let meeting = Mode::parse("meeting").unwrap();
    bus.publish(capture(&["firefox"], &["firefox"]));
    assert_eq!(next_modes(&mut rx).await, None, "not a voice app");
    bus.publish(capture(&["firefox", "vesktop"], &["vesktop"]));
    assert_eq!(next_modes(&mut rx).await, Some(vec![meeting.clone()]));
    bus.publish(capture(&[], &[]));
    assert_eq!(next_modes(&mut rx).await, Some(vec![]));
    bus.publish(Event::FocusChanged(Some("Zoom".into())));
    assert_eq!(next_modes(&mut rx).await, Some(vec![meeting]));
    bus.publish(Event::FocusChanged(Some("kitty".into())));
    assert_eq!(next_modes(&mut rx).await, Some(vec![]));
}

/// A schedule slot (136) on the real features: the window's short form,
/// the theme's mode and a random wallpaper set; the sharing preset outranks
/// it as any mode.
#[spectra_core::rt::test]
async fn a_schedule_slot_holds_theme_mode_and_a_random_set() {
    use spectra_rules::SettingsInfo;
    let c = cfg(r#"
[modes.always]
priority = 5
hidden = true
# An empty window, negated: on at any hour the test runs.
active_while = { not = { time = "00:00-00:00" } }
set = { "theme.mode" = "light", "wallpaper.group" = { random = ["calm", "forest"], every = "45m" } }
"#);
    let (_bus, mut rx) = start(c, &[]);
    let s = part::<SettingsInfo>(&mut rx, |s| s.0["theme.mode"] == "light")
        .await
        .expect("the slot holds light");
    let g = s.0["wallpaper.group"].as_str().unwrap();
    assert!(["calm", "forest"].contains(&g), "{g}");
}

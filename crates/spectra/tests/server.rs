use std::time::Duration;

use spectra::server::{SETTLE, bind, serve_with};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{Manual, Mode};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::time::timeout;

type Reader = spectra_core::rt::io::Lines<BufReader<spectra_core::rt::net::UnixStream>>;

async fn start() -> (tempfile::TempDir, std::path::PathBuf, Bus) {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("s.sock");
    let bus = Bus::new();
    let l = bind(&path).unwrap();
    spectra_core::rt::spawn(serve_with(l, bus.clone(), SETTLE));
    (dir, path, bus)
}

async fn connect(path: &std::path::Path) -> (Reader, spectra_core::rt::net::UnixStream) {
    let s = UnixStream::connect(path).await.unwrap();
    let (r, w) = (s.clone(), s);
    (BufReader::new(r).lines(), w)
}

async fn next(r: &mut Reader) -> String {
    timeout(Duration::from_secs(2), r.next_line())
        .await
        .expect("timeout")
        .unwrap()
        .expect("eof")
}

#[spectra_core::rt::test]
async fn client_gets_hello_then_state() {
    let (_d, p, bus) = start().await;
    bus.publish(spectra::features::defaults(
        &spectra::features::list(Default::default()).unwrap(),
    ));
    let (mut r, _w) = connect(&p).await;
    assert_eq!(next(&mut r).await, r#"{"type":"hello","version":1}"#);
    let mut v = serde_json::Value::Null;
    while v.get("bar").is_none() {
        v = serde_json::from_str(&next(&mut r).await).unwrap();
    }
    let want: serde_json::Value =
        serde_json::from_str(include_str!("fixtures/state-default.json")).unwrap();
    assert_eq!(v, want);
}

#[spectra_core::rt::test]
async fn state_pushed_on_change() {
    let (_d, p, bus) = start().await;
    let (mut r, _w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    bus.publish(Event::ModesChanged(vec![Mode::Gaming]));
    assert!(next(&mut r).await.contains(r#""modes":["gaming"]"#));
}

#[spectra_core::rt::test]
async fn mode_message_becomes_event() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"mode\",\"mode\":\"gaming\",\"setting\":\"on\"}\n")
        .await
        .unwrap();
    let ev = timeout(Duration::from_secs(2), sub.recv())
        .await
        .unwrap()
        .unwrap();
    assert_eq!(
        ev,
        Event::Client(ClientMsg::Mode {
            mode: Mode::Gaming,
            setting: Manual::On
        })
    );
}

/// A one-shot client (`spectra settings`) writes and exits; a state push
/// that then fails to reach it must not drop the line it sent.
#[spectra_core::rt::test]
async fn a_closed_client_line_still_arrives() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"settings\",\"page\":\"wifi\"}\n")
        .await
        .unwrap();
    drop((r, w));
    bus.publish(Event::ModesChanged(vec![Mode::Gaming]));
    let got = timeout(Duration::from_secs(2), async {
        loop {
            if let Event::Client(ClientMsg::Settings { page }) = sub.recv().await.unwrap() {
                return page;
            }
        }
    })
    .await
    .expect("the settings line was dropped");
    assert_eq!(got.as_deref(), Some("wifi"));
}

#[spectra_core::rt::test]
async fn sharing_mode_message_becomes_event() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"mode\",\"mode\":\"sharing\",\"setting\":\"on\"}\n")
        .await
        .unwrap();
    let ev = timeout(Duration::from_secs(2), sub.recv())
        .await
        .unwrap()
        .unwrap();
    assert_eq!(
        ev,
        Event::Client(ClientMsg::Mode {
            mode: Mode::Sharing,
            setting: Manual::On
        })
    );
}

#[spectra_core::rt::test]
async fn garbage_line_gets_error_and_connection_survives() {
    let (_d, p, bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    w.write_all(b"nope\n").await.unwrap();
    assert!(next(&mut r).await.starts_with(r#"{"type":"error""#));
    bus.publish(Event::ModesChanged(vec![Mode::Gaming]));
    assert!(next(&mut r).await.contains(r#""modes":["gaming"]"#));
}

#[spectra_core::rt::test]
async fn stale_socket_removed() {
    let dir = tempfile::tempdir().unwrap();
    let p = dir.path().join("s.sock");
    std::fs::write(&p, b"").unwrap();
    bind(&p).unwrap();
}

#[spectra_core::rt::test]
async fn live_socket_refused() {
    let dir = tempfile::tempdir().unwrap();
    let p = dir.path().join("s.sock");
    let _first = bind(&p).unwrap();
    let e = bind(&p).unwrap_err();
    assert!(e.to_string().contains("already running"), "{e}");
}

#[spectra_core::rt::test]
async fn late_client_gets_current_state() {
    let (_d, p, bus) = start().await;
    bus.publish(Event::ModesChanged(vec![Mode::Gaming]));
    spectra_core::rt::time::sleep(Duration::from_millis(100)).await;
    let (mut r, _w) = connect(&p).await;
    next(&mut r).await;
    assert!(next(&mut r).await.contains(r#""modes":["gaming"]"#));
}

fn notif(id: u32) -> spectra_core::model::Notif {
    spectra_core::model::Notif {
        id,
        app: "Fake".into(),
        summary: "hello".into(),
        body: String::new(),
        icon: String::new(),
        image: None,
        urgency: spectra_core::model::Urgency::Normal,
        actions: vec![],
        time: 1,
        desktop_entry: None,
        origin: None,
        category: None,
        reply_placeholder: None,
    }
}

async fn expect_event(sub: &mut spectra_core::rt::sync::broadcast::Receiver<Event>, want: Event) {
    let ev = timeout(Duration::from_secs(2), sub.recv())
        .await
        .unwrap()
        .unwrap();
    assert_eq!(ev, want);
}

#[spectra_core::rt::test]
async fn history_request_gets_reply_only_to_requester() {
    let (_d, p, bus) = start().await;
    bus.publish(Event::HistoryChanged(std::sync::Arc::new(vec![notif(7)])));
    spectra_core::rt::time::sleep(Duration::from_millis(100)).await;
    let (mut r1, mut w1) = connect(&p).await;
    let (mut r2, _w2) = connect(&p).await;
    next(&mut r1).await;
    next(&mut r1).await;
    next(&mut r2).await;
    next(&mut r2).await;
    w1.write_all(b"{\"type\":\"history\"}\n").await.unwrap();
    let l = next(&mut r1).await;
    assert!(
        l.starts_with(r#"{"type":"history","items":[{"id":7"#),
        "{l}"
    );
    // The second client sees nothing (not even a state push).
    assert!(
        timeout(Duration::from_millis(300), r2.next_line())
            .await
            .is_err()
    );
}

#[spectra_core::rt::test]
async fn dismiss_becomes_event() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"dismiss\",\"id\":3}\n")
        .await
        .unwrap();
    expect_event(&mut sub, Event::Client(ClientMsg::Dismiss { id: 3 })).await;
}

#[spectra_core::rt::test]
async fn invoke_becomes_event() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"invoke\",\"id\":3,\"action\":\"default\"}\n")
        .await
        .unwrap();
    expect_event(
        &mut sub,
        Event::Client(ClientMsg::Invoke {
            id: 3,
            action: "default".into(),
        }),
    )
    .await;
}

#[spectra_core::rt::test]
async fn clear_becomes_event() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"clear\"}\n").await.unwrap();
    expect_event(&mut sub, Event::Client(ClientMsg::Clear)).await;
}

#[spectra_core::rt::test]
async fn history_reply_serving_false_before_module() {
    let (_d, p, bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"history\"}\n").await.unwrap();
    assert_eq!(
        next(&mut r).await,
        r#"{"type":"history","items":[],"serving":false}"#
    );
    // Once the module publishes, the daemon is serving (even when empty).
    bus.publish(Event::HistoryChanged(std::sync::Arc::new(vec![])));
    next(&mut r).await; // the history_rev bump
    w.write_all(b"{\"type\":\"history\"}\n").await.unwrap();
    assert_eq!(
        next(&mut r).await,
        r#"{"type":"history","items":[],"serving":true}"#
    );
}

#[spectra_core::rt::test]
async fn delete_message_publishes() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"delete\",\"id\":4}\n")
        .await
        .unwrap();
    expect_event(&mut sub, Event::Client(ClientMsg::Delete { id: 4 })).await;
}

#[spectra_core::rt::test]
async fn capture_messages_publish_events() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(
        b"{\"type\":\"screenshot_taken\",\"file\":\"pick-1-2.png\"}\n{\"type\":\"screenshot_monitor\"}\n{\"type\":\"record\",\"region\":true,\"sound\":false,\"clipboard\":true}\n{\"type\":\"record_pause\"}\n",
    )
    .await
    .unwrap();
    expect_event(
        &mut sub,
        Event::Client(ClientMsg::ScreenshotTaken {
            file: "pick-1-2.png".into(),
        }),
    )
    .await;
    expect_event(&mut sub, Event::Client(ClientMsg::ScreenshotMonitor)).await;
    expect_event(
        &mut sub,
        Event::Client(ClientMsg::Record {
            region: true,
            sound: false,
            clipboard: true,
        }),
    )
    .await;
    expect_event(&mut sub, Event::Client(ClientMsg::RecordPause)).await;
}

#[spectra_core::rt::test]
async fn launcher_default_before_publish() {
    let (_d, p, _bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"launcher\"}\n").await.unwrap();
    assert_eq!(
        next(&mut r).await,
        r#"{"type":"launcher","counts":{},"hidden":[],"terminal":["kitty"],"look":"tint","position":"bottom","favourites":[],"prefix":">","commands":[],"countdown_s":5,"super_tap":{"when":"not_fullscreen","hold_ms":400}}"#
    );
}

#[spectra_core::rt::test]
async fn launcher_reply_after_publish() {
    let (_d, p, bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    bus.publish(Event::LauncherChanged(std::sync::Arc::new(
        spectra_core::model::LauncherInfo {
            counts: [("firefox".to_string(), 3)].into(),
            hidden: vec!["yazi".into()],
            terminal: vec!["foot".into()],
            look: spectra_core::model::LauncherLook::Filled,
            position: spectra_core::model::LauncherPosition::Bar,
            favourites: vec!["kitty".into()],
            ..Default::default()
        },
    )));
    // The server caches asynchronously; retry until it has seen the event.
    let want = r#"{"type":"launcher","counts":{"firefox":3},"hidden":["yazi"],"terminal":["foot"],"look":"filled","position":"bar","favourites":["kitty"],"prefix":">","commands":[],"countdown_s":5,"super_tap":{"when":"not_fullscreen","hold_ms":400}}"#;
    let mut last = String::new();
    for _ in 0..50 {
        w.write_all(b"{\"type\":\"launcher\"}\n").await.unwrap();
        last = next(&mut r).await;
        if last == want {
            return;
        }
        spectra_core::rt::time::sleep(Duration::from_millis(20)).await;
    }
    panic!("never saw published info, last reply: {last}");
}

#[spectra_core::rt::test]
async fn super_tap_answers_only_a_counted_tap() {
    let (_d, p, _bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    let tap = |event: &str, fullscreen: bool| {
        format!("{{\"type\":\"launcher_tap\",\"event\":\"{event}\",\"fullscreen\":{fullscreen}}}\n")
    };
    w.write_all(tap("down", false).as_bytes()).await.unwrap();
    w.write_all(tap("up", false).as_bytes()).await.unwrap();
    assert_eq!(next(&mut r).await, r#"{"type":"launcher_toggle"}"#);
    // Interrupted, then fullscreen (default `not_fullscreen`): no answer,
    // so the next line is the reply to `launcher`.
    for (ev, fs) in [
        ("down", false),
        ("interrupt", false),
        ("up", false),
        ("down", true),
        ("up", true),
    ] {
        w.write_all(tap(ev, fs).as_bytes()).await.unwrap();
    }
    w.write_all(b"{\"type\":\"launcher\"}\n").await.unwrap();
    assert!(next(&mut r).await.starts_with(r#"{"type":"launcher","#));
}

#[spectra_core::rt::test]
async fn launched_reaches_bus() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"launched\",\"app\":\"firefox\"}\n")
        .await
        .unwrap();
    expect_event(
        &mut sub,
        Event::Client(ClientMsg::Launched {
            app: "firefox".into(),
        }),
    )
    .await;
}

#[spectra_core::rt::test]
async fn launcher_run_reaches_bus() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"launcher_run\",\"id\":\"power.suspend\"}\n")
        .await
        .unwrap();
    expect_event(
        &mut sub,
        Event::Client(ClientMsg::LauncherRun {
            id: "power.suspend".into(),
        }),
    )
    .await;
}

#[spectra_core::rt::test]
async fn calc_burst_gets_every_reply() {
    // Typing fast sends several requests in one go; the last reply must not
    // wait for the next request (the launcher showed no result).
    let (_d, p, _bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    w.write_all(
        b"{\"type\":\"calc\",\"expr\":\"2\",\"force\":true}\n{\"type\":\"calc\",\"expr\":\"2+\",\"force\":true}\n{\"type\":\"calc\",\"expr\":\"2+2\",\"force\":true}\n",
    )
    .await
    .unwrap();
    let mut got = Vec::new();
    for _ in 0..3 {
        got.push(next(&mut r).await);
    }
    assert!(
        got[2].contains("\"expr\":\"2+2\",\"value\":\"4\""),
        "{got:?}"
    );
}

#[spectra_core::rt::test]
async fn calc_replies() {
    let (_d, p, _bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"calc\",\"expr\":\"6*7\"}\n")
        .await
        .unwrap();
    assert_eq!(
        next(&mut r).await,
        r#"{"type":"calc","expr":"6*7","value":"42","error":null}"#
    );
    w.write_all(b"{\"type\":\"calc\",\"expr\":\"firefox\"}\n")
        .await
        .unwrap();
    assert_eq!(
        next(&mut r).await,
        r#"{"type":"calc","expr":"firefox","value":null,"error":null}"#
    );
}

fn list_one() -> std::sync::Arc<spectra_core::model::WallpaperList> {
    std::sync::Arc::new(spectra_core::model::WallpaperList {
        dir: "/w".into(),
        items: vec![spectra_core::model::WallpaperItem {
            path: "/w/a.jpg".into(),
            rel: "a.jpg".into(),
            private: false,
            thumb: None,
        }],
        ..Default::default()
    })
}

const LIST_ONE: &str = r#"{"type":"wallpapers","dir":"/w","items":[{"path":"/w/a.jpg","rel":"a.jpg","private":false}],"modes":{},"private":[],"private_config":[],"choices":false,"sets":[],"set":null}"#;

#[spectra_core::rt::test]
async fn wallpapers_request_replies_and_rescans() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    bus.publish(Event::WallpaperListChanged(list_one()));
    // The change push arrives first and proves the cache holds the list.
    assert_eq!(next(&mut r).await, LIST_ONE);
    w.write_all(b"{\"type\":\"wallpapers\"}\n").await.unwrap();
    // No further change is pending, so this line is the request's reply.
    assert_eq!(next(&mut r).await, LIST_ONE);
    loop {
        let ev = timeout(Duration::from_secs(2), sub.recv())
            .await
            .unwrap()
            .unwrap();
        if ev == Event::Client(ClientMsg::Wallpapers) {
            break;
        }
    }
}

#[spectra_core::rt::test]
async fn wallpapers_pushed_on_change() {
    let (_d, p, bus) = start().await;
    let (mut r, _w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    bus.publish(Event::WallpaperListChanged(list_one()));
    assert_eq!(next(&mut r).await, LIST_ONE);
}

#[spectra_core::rt::test]
async fn wallpaper_set_publishes() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"wallpaper\",\"path\":\"/a.jpg\",\"monitor\":null}\n")
        .await
        .unwrap();
    expect_event(
        &mut sub,
        Event::Client(ClientMsg::Wallpaper {
            path: "/a.jpg".into(),
            monitor: None,
        }),
    )
    .await;
    let _ = bus;
}

#[spectra_core::rt::test]
async fn lock_messages_publish_events() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(
        b"{\"type\":\"lock\"}\n{\"type\":\"locked\",\"locked\":true}\n{\"type\":\"idle\",\"stage\":\"lock\",\"idle\":true}\n{\"type\":\"lock_failed\"}\n",
    )
    .await
    .unwrap();
    let mut got = Vec::new();
    for _ in 0..4 {
        got.push(
            timeout(Duration::from_secs(2), sub.recv())
                .await
                .unwrap()
                .unwrap(),
        );
    }
    assert_eq!(
        got,
        vec![
            Event::LockRequest,
            Event::LockChanged(true),
            Event::Client(ClientMsg::Idle {
                stage: spectra_core::model::IdleStage::Lock,
                idle: true
            }),
            Event::Client(ClientMsg::LockFailed),
        ]
    );
}

#[spectra_core::rt::test]
async fn brightness_message_publishes_event() {
    use spectra_core::model::BrightnessChange;
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(
        b"{\"type\":\"brightness\",\"monitor\":\"DP-1\",\"value\":55}\n{\"type\":\"brightness\",\"step\":-2}\n{\"type\":\"brightness\",\"value\":1,\"step\":1}\n{\"type\":\"brightness\",\"value\":101}\n",
    )
    .await
    .unwrap();
    let mut got = Vec::new();
    for _ in 0..2 {
        got.push(
            timeout(Duration::from_secs(2), sub.recv())
                .await
                .unwrap()
                .unwrap(),
        );
    }
    assert_eq!(
        got,
        vec![
            Event::BrightnessSet {
                monitor: Some("DP-1".into()),
                change: BrightnessChange::Value(55)
            },
            Event::BrightnessSet {
                monitor: None,
                change: BrightnessChange::Step(-2)
            },
        ]
    );
    let mut errors = 0;
    while errors < 2 {
        let msg = next(&mut r).await;
        if msg.contains("\"type\":\"error\"") {
            assert!(msg.contains("brightness: "), "{msg}");
            errors += 1;
        }
    }
}

fn forecast_one() -> std::sync::Arc<spectra_core::model::WeatherForecast> {
    std::sync::Arc::new(spectra_core::model::WeatherForecast {
        hourly: Vec::new(),
        daily: vec![spectra_core::model::WeatherDay {
            date: "2026-11-03".into(),
            condition: spectra_core::model::WeatherCondition::Clear,
            high: Some(14.2),
            low: None,
            sunrise: None,
            sunset: None,
        }],
    })
}

const FORECAST_ONE: &str = r#"{"type":"weather","hourly":[],"daily":[{"date":"2026-11-03","condition":"clear","high":14.2,"low":null,"sunrise":null,"sunset":null}]}"#;

#[spectra_core::rt::test]
async fn weather_request_gets_forecast() {
    let (_d, p, bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    // Before any publish the reply is empty lists.
    w.write_all(b"{\"type\":\"weather\"}\n").await.unwrap();
    assert_eq!(
        next(&mut r).await,
        r#"{"type":"weather","hourly":[],"daily":[]}"#
    );
    // A publish is pushed to the client.
    bus.publish(Event::WeatherForecastChanged(forecast_one()));
    assert_eq!(next(&mut r).await, FORECAST_ONE);
    // A later ask replies with the cached forecast.
    w.write_all(b"{\"type\":\"weather\"}\n").await.unwrap();
    assert_eq!(next(&mut r).await, FORECAST_ONE);
}

#[spectra_core::rt::test]
async fn own_capture_publishes_then_replies() {
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    let long = "x".repeat(65);
    w.write_all(
        format!("{{\"type\":\"own_capture\",\"monitors\":[\"DP-1\",\"\",\"{long}\"]}}\n")
            .as_bytes(),
    )
    .await
    .unwrap();
    expect_event(
        &mut sub,
        Event::OwnCapture {
            monitors: vec!["DP-1".into()],
            windows: vec![],
        },
    )
    .await;
    loop {
        if next(&mut r).await.contains("\"own_capture_ok\"") {
            break;
        }
    }
}

/// Plays the gaming module: answers every `GameQuery` with `reply(query)`.
fn fake_gaming(
    bus: &Bus,
    reply: fn(&spectra_core::model::GameQuery) -> spectra_core::model::GameReply,
) {
    let mut rx = bus.subscribe();
    let bus = bus.clone();
    spectra_core::rt::spawn(async move {
        while let Ok(e) = rx.recv().await {
            if let Event::GameQuery { id, query } = e {
                let reply = std::sync::Arc::new(reply(&query));
                bus.publish(Event::GameReply { id, reply });
            }
        }
    });
}

#[spectra_core::rt::test]
async fn game_requests_reach_module_and_reply() {
    use spectra_core::model::{GameMarks, GameQuery, GameReply};
    let (_d, p, bus) = start().await;
    fake_gaming(&bus, |q| match q {
        GameQuery::Mark(c) => GameReply::Marks(GameMarks {
            marked: c.clone(),
            unmarked: vec![],
        }),
        GameQuery::Status => GameReply::Status(None),
        _ => GameReply::Marks(GameMarks::default()),
    });
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"game_mark\",\"classes\":[\"a\",\"\",\"b\"]}\n")
        .await
        .unwrap();
    assert_eq!(
        next(&mut r).await,
        r#"{"type":"game_marks","marked":["a","b"],"unmarked":[]}"#
    );
    w.write_all(b"{\"type\":\"game_status\"}\n").await.unwrap();
    assert_eq!(next(&mut r).await, r#"{"type":"game_status","game":null}"#);
}

#[spectra_core::rt::test]
async fn game_mark_without_classes_is_error() {
    let (_d, p, _bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"game_unmark\",\"classes\":[\"\"]}\n")
        .await
        .unwrap();
    assert_eq!(
        next(&mut r).await,
        r#"{"type":"error","message":"no class given"}"#
    );
}

#[spectra_core::rt::test]
async fn game_request_without_module_times_out() {
    let (_d, p, _bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"game_windows\"}\n").await.unwrap();
    let l = timeout(Duration::from_secs(4), r.next_line())
        .await
        .unwrap()
        .unwrap()
        .unwrap();
    assert_eq!(
        l,
        r#"{"type":"error","message":"game detection did not answer"}"#
    );
}

// --- Config hot reload -------------------------------------------------

async fn start_settle(ms: u64) -> (tempfile::TempDir, std::path::PathBuf, Bus) {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("s.sock");
    let bus = Bus::new();
    let l = bind(&path).unwrap();
    spectra_core::rt::spawn(spectra::server::serve_with(
        l,
        bus.clone(),
        Duration::from_millis(ms),
    ));
    (dir, path, bus)
}

fn popup() -> spectra_core::model::Notif {
    serde_json::from_value(serde_json::json!({
        "id": 1, "app": "a", "summary": "s", "body": "", "icon": "", "image": null,
        "urgency": "normal", "actions": [], "time": 0
    }))
    .unwrap()
}

#[spectra_core::rt::test]
async fn config_error_is_in_state() {
    let (_d, p, bus) = start().await;
    let (mut r, _w) = connect(&p).await;
    next(&mut r).await;
    let v: serde_json::Value = serde_json::from_str(&next(&mut r).await).unwrap();
    assert_eq!(v["config_error"], serde_json::Value::Null);
    bus.publish(Event::ConfigError(Some("bad".into())));
    let v: serde_json::Value = serde_json::from_str(&next(&mut r).await).unwrap();
    assert_eq!(v["config_error"], "bad");
    bus.publish(Event::ConfigError(None));
    let v: serde_json::Value = serde_json::from_str(&next(&mut r).await).unwrap();
    assert_eq!(v["config_error"], serde_json::Value::Null);
}

#[spectra_core::rt::test]
async fn config_warnings_are_in_state() {
    let (_d, p, bus) = start().await;
    let (mut r, _w) = connect(&p).await;
    next(&mut r).await;
    let v: serde_json::Value = serde_json::from_str(&next(&mut r).await).unwrap();
    assert_eq!(v["config_warnings"], serde_json::json!([]));
    let w = "bar: unknown entry \"home\" (left out)".to_string();
    bus.publish(Event::ConfigWarnings(vec![w.clone()]));
    let v: serde_json::Value = serde_json::from_str(&next(&mut r).await).unwrap();
    assert_eq!(v["config_warnings"], serde_json::json!([w]));
    assert_eq!(v["config_error"], serde_json::Value::Null);
}

#[spectra_core::rt::test]
async fn reload_sends_hello_keeps_view_then_drops_stale() {
    let (_d, p, bus) = start_settle(300).await;
    let (mut r, _w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    bus.publish(Event::slice(vec![popup()]));
    bus.publish(Event::ModesChanged(vec![Mode::Gaming]));
    bus.publish(Event::ConfigError(Some("bad".into())));
    let mut last = String::new();
    while !last.contains("bad") {
        last = next(&mut r).await;
    }
    bus.publish(Event::ConfigReloaded);
    // The new modules publish their defaults first.
    bus.publish(Event::Defaults(vec![
        spectra_core::slice::Slice::default_of::<Vec<spectra_core::model::Notif>>(),
    ]));
    // A fresh hello, then the last view (nothing blanks during the reload).
    assert_eq!(next(&mut r).await, r#"{"type":"hello","version":1}"#);
    let v: serde_json::Value = serde_json::from_str(&next(&mut r).await).unwrap();
    assert_eq!(v["popups"].as_array().unwrap().len(), 1);
    assert_eq!(
        v["config_error"],
        serde_json::Value::Null,
        "a valid config is in use"
    );
    // The new modules republish modes only; changes show at once.
    bus.publish(Event::ModesChanged(vec![Mode::Sharing]));
    let v: serde_json::Value = serde_json::from_str(&next(&mut r).await).unwrap();
    assert_eq!(v["modes"], serde_json::json!(["sharing"]));
    assert_eq!(v["popups"].as_array().unwrap().len(), 1);
    // After the settle window, what nobody republished is gone.
    let v: serde_json::Value = serde_json::from_str(&next(&mut r).await).unwrap();
    assert_eq!(v["popups"], serde_json::json!([]));
    assert_eq!(v["modes"], serde_json::json!(["sharing"]));
    assert_eq!(v["config_error"], serde_json::Value::Null);
}

#[spectra_core::rt::test]
async fn reload_keeps_history_rev_rising() {
    let (_d, p, bus) = start_settle(200).await;
    let (mut r, _w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    bus.publish(Event::HistoryChanged(std::sync::Arc::new(vec![])));
    bus.publish(Event::HistoryChanged(std::sync::Arc::new(vec![])));
    let mut last = String::new();
    while !last.contains(r#""history_rev":2"#) {
        last = next(&mut r).await;
    }
    bus.publish(Event::ConfigReloaded);
    bus.publish(Event::HistoryChanged(std::sync::Arc::new(vec![])));
    let mut rev = 0;
    for _ in 0..4 {
        let l = next(&mut r).await;
        if let Ok(v) = serde_json::from_str::<serde_json::Value>(&l)
            && v["type"] == "state"
        {
            rev = v["history_rev"].as_u64().unwrap();
            assert!(rev >= 2, "{rev}");
        }
        if rev == 3 {
            break;
        }
    }
    assert_eq!(rev, 3);
}

#[spectra_core::rt::test]
async fn dnd_message_becomes_event() {
    use spectra_core::model::DndChange;
    let (_d, p, bus) = start().await;
    let mut sub = bus.subscribe();
    let (mut r, mut w) = connect(&p).await;
    next(&mut r).await;
    w.write_all(b"{\"type\":\"dnd\",\"set\":\"toggle\"}\n")
        .await
        .unwrap();
    expect_event(
        &mut sub,
        Event::Client(ClientMsg::Dnd {
            set: DndChange::Toggle,
        }),
    )
    .await;
}

#[spectra_core::rt::test]
async fn dnd_state_pushed() {
    use spectra_core::model::NotificationsInfo;
    let (_d, p, bus) = start().await;
    let (mut r, _w) = connect(&p).await;
    next(&mut r).await;
    next(&mut r).await;
    bus.publish(Event::slice(NotificationsInfo {
        dnd: true,
        ..Default::default()
    }));
    let v: serde_json::Value = serde_json::from_str(&next(&mut r).await).unwrap();
    assert_eq!(v["notifications"]["dnd"], true);
}

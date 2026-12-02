use std::sync::Mutex;
use std::sync::atomic::{AtomicUsize, Ordering};

use spectra_core::model::Snapshot;
use spectra_core::rt::net::UnixListener;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_music_core::config::Account;

use super::*;
use std::sync::Arc;

fn account() -> Account {
    toml_account()
}

fn toml_account() -> Account {
    let c = spectra_music_core::config::parse_music_toml(
        "[[accounts]]\nname = \"home\"\nurl = \"https://m.invalid\"\nusername = \"me\"\n",
    )
    .unwrap();
    c.accounts[0].clone()
}

fn cfg(on: bool) -> Config {
    Config {
        enable: on,
        accounts: if on { vec![account()] } else { vec![] },
        ..Default::default()
    }
}

async fn info(rx: &mut Receiver<Event>, f: impl Fn(&MusicInfo) -> bool) -> MusicInfo {
    spectra_core::rt::time::timeout(Duration::from_secs(5), async {
        loop {
            if let Ok(e) = rx.recv().await
                && let Some(i) = e.part::<MusicInfo>()
                && f(i)
            {
                return (*i).clone();
            }
        }
    })
    .await
    .expect("state.music")
}

fn monitor(name: &str) -> Monitor {
    Monitor {
        name: name.into(),
        x: 0,
        width: 1920,
        height: 1080,
        active_ws: 1,
        special_ws: None,
        description: String::new(),
        ..Default::default()
    }
}

#[spectra_core::rt::test]
async fn mirrors_the_service_with_monitors_and_tells_it_about_shares() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("m.sock");
    let listener = UnixListener::bind(&sock).unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let spawns = Arc::new(AtomicUsize::new(0));
    let s2 = spawns.clone();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: sock.clone(),
            cfg: cfg(true),
            spawn: Box::new(move |_| {
                s2.fetch_add(1, Ordering::Relaxed);
                Ok(())
            }),
            build: Build::default(),
        },
    ));
    let (s, _) = listener.accept().await.unwrap();
    let mut lines = BufReader::new(s.clone()).lines();
    let mut w = s;
    assert_eq!(
        lines.next_line().await.unwrap().unwrap(),
        r#"{"type":"hello","client":"spectra"}"#
    );
    assert_eq!(
        lines.next_line().await.unwrap().unwrap(),
        r#"{"type":"host","sharing":false}"#
    );
    let state = ServerMsg::State {
        music: Box::new(MusicInfo {
            enable: true,
            status: "ok".into(),
            monitor: "main".into(),
            player: Some(spectra_music_core::model::MusicPlayerInfo {
                playing: true,
                duration: 214.0,
                track: spectra_music_core::model::MusicTrack {
                    id: "home:t1".into(),
                    title: "Never Found the Time".into(),
                    artist: "America".into(),
                    album: "Hat Trick".into(),
                    album_id: Some("home:al1".into()),
                    cover: Some("/state/music/covers/home@al1-600.jpg".into()),
                    duration: 214,
                    ..Default::default()
                },
                ..Default::default()
            }),
            accounts: vec![spectra_music_core::model::MusicAccountInfo {
                name: "books".into(),
                libraries: vec![spectra_music_core::model::MusicLibraryRef {
                    id: "l1".into(),
                    name: "Private".into(),
                    ..Default::default()
                }],
                ..Default::default()
            }],
            ..Default::default()
        }),
    };
    w.write_all(protocol::line(&state).as_bytes())
        .await
        .unwrap();
    let i = info(&mut rx, |i| i.status == "ok").await;
    // Library names (086) stay with the app: never in Spectra's state.
    assert_eq!(i.accounts[0].name, "books");
    assert!(i.accounts[0].libraries.is_empty());
    // Track text, ids and cover never reach the daemon's state (privacy).
    let json = serde_json::to_string(&i).unwrap();
    for secret in ["Never Found", "America", "Hat Trick", "home:t1", "covers"] {
        assert!(!json.contains(secret), "{secret} in state.music: {json}");
    }
    let p = i.player.as_ref().unwrap();
    assert!(p.playing);
    assert_eq!(p.track.duration, 214);
    bus.publish(Event::WindowsChanged(Snapshot {
        monitors: vec![monitor("DP-1"), monitor("DP-2")],
        windows: vec![],
    }));
    bus.publish(Event::RolesChanged(Roles {
        main: Some("DP-2".into()),
        comms: None,
        media: None,
        ..Default::default()
    }));
    let i = info(&mut rx, |i| !i.monitors.is_empty()).await;
    assert_eq!(i.monitors, vec!["DP-2".to_string()]);
    bus.publish(Event::settings("privacy", [("music", true.into())]));
    assert_eq!(
        lines.next_line().await.unwrap().unwrap(),
        r#"{"type":"host","sharing":true}"#
    );
    assert_eq!(spawns.load(Ordering::Relaxed), 0, "one answered");
    // Quit on purpose: gone, and not started again from here.
    w.write_all(protocol::line(&ServerMsg::Bye).as_bytes())
        .await
        .unwrap();
    drop(w);
    drop(lines);
    drop(listener);
    info(&mut rx, |i| i.status == "connecting").await;
    spectra_core::rt::time::sleep(Duration::from_millis(1500)).await;
    assert_eq!(spawns.load(Ordering::Relaxed), 0);
}

#[spectra_core::rt::test]
async fn starts_the_service_only_when_music_is_on() {
    let d = tempfile::tempdir().unwrap();
    for (on, want) in [(true, true), (false, false)] {
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        let asked = Arc::new(Mutex::new(Vec::new()));
        let a2 = asked.clone();
        let t = spectra_core::rt::spawn(run(
            bus.clone(),
            Opts {
                socket: d.path().join("none.sock"),
                cfg: cfg(on),
                spawn: Box::new(move |take_over| {
                    a2.lock().unwrap().push(take_over);
                    Ok(())
                }),
                build: Build::default(),
            },
        ));
        let i = info(&mut rx, |_| true).await;
        assert_eq!(i.status, if on { "connecting" } else { "off" });
        spectra_core::rt::time::sleep(Duration::from_millis(300)).await;
        assert_eq!(*asked.lock().unwrap() == vec![false], want);
        t.abort();
    }
}

/// A fresh install (106 fix): music on, no account anywhere yet. The
/// service still starts: the app's Add account needs it.
#[spectra_core::rt::test]
async fn starts_the_service_with_no_account_yet() {
    let d = tempfile::tempdir().unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let asked = Arc::new(Mutex::new(Vec::new()));
    let a2 = asked.clone();
    let t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: d.path().join("none.sock"),
            cfg: Config {
                enable: true,
                ..Default::default()
            },
            spawn: Box::new(move |take_over| {
                a2.lock().unwrap().push(take_over);
                Ok(())
            }),
            build: Build::default(),
        },
    ));
    let i = info(&mut rx, |_| true).await;
    assert_eq!(i.status, "connecting", "the service tells");
    spectra_core::rt::time::sleep(Duration::from_millis(300)).await;
    assert_eq!(*asked.lock().unwrap(), vec![false]);
    t.abort();
}

/// A fake service for one connection: reads the daemon's hello and host,
/// says `hello` (and `bye`), then closes and goes.
async fn serve_once(l: UnixListener, sock: &std::path::Path, bye: bool) {
    let (s, _) = l.accept().await.unwrap();
    let mut r = BufReader::new(s.clone()).lines();
    r.next_line().await.unwrap();
    r.next_line().await.unwrap();
    let mut w = s;
    let hello = ServerMsg::Hello {
        version: protocol::VERSION,
        pid: 1,
        build: String::new(),
        exe: String::new(),
    };
    let mut out = protocol::line(&hello);
    if bye {
        out.push_str(&protocol::line(&ServerMsg::Bye));
    }
    w.write_all(out.as_bytes()).await.unwrap();
    drop((w, r, l));
    std::fs::remove_file(sock).unwrap();
}

/// 2026-11-22: a quit (`bye`) holds until a service answers again (the
/// app, the shell); one gone after that is started again.
#[spectra_core::rt::test]
async fn a_quit_holds_until_a_service_answers_again() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("m.sock");
    let n = Arc::new(AtomicUsize::new(0));
    let n2 = n.clone();
    let first = serve_once(UnixListener::bind(&sock).unwrap(), &sock, true);
    let bus = Bus::new();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: sock.clone(),
            cfg: cfg(true),
            spawn: Box::new(move |_| {
                n2.fetch_add(1, Ordering::Relaxed);
                Ok(())
            }),
            build: Build::default(),
        },
    ));
    first.await;
    spectra_core::rt::time::sleep(Duration::from_millis(1500)).await;
    assert_eq!(n.load(Ordering::Relaxed), 0, "quit on purpose");
    serve_once(UnixListener::bind(&sock).unwrap(), &sock, false).await;
    spectra_core::rt::time::sleep(Duration::from_millis(500)).await;
    assert_eq!(n.load(Ordering::Relaxed), 1, "gone without a quit");
}

/// 108: a service of another install (an older store path after
/// `home-manager switch`) is taken over once (playback goes on); a reconnect
/// to the same one before it goes asks nothing more.
#[spectra_core::rt::test]
async fn another_install_is_taken_over_once() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("m.sock");
    let l = UnixListener::bind(&sock).unwrap();
    let asked = Arc::new(Mutex::new(Vec::new()));
    let a2 = asked.clone();
    let bus = Bus::new();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: sock.clone(),
            cfg: cfg(true),
            spawn: Box::new(move |take_over| {
                a2.lock().unwrap().push(take_over);
                Ok(())
            }),
            build: Build {
                exe: "/nix/store/new/bin/.spectra-music-wrapped".into(),
                id: "2-2.0".into(),
            },
        },
    ));
    for _ in 0..2 {
        let (s, _) = l.accept().await.unwrap();
        let mut r = BufReader::new(s.clone()).lines();
        r.next_line().await.unwrap();
        r.next_line().await.unwrap();
        let mut w = s;
        let hello = ServerMsg::Hello {
            version: protocol::VERSION,
            pid: 42,
            build: "1-1.0".into(),
            exe: "/nix/store/old/bin/.spectra-music-wrapped".into(),
        };
        w.write_all(protocol::line(&hello).as_bytes())
            .await
            .unwrap();
        spectra_core::rt::time::sleep(Duration::from_millis(300)).await;
        drop((w, r));
    }
    assert_eq!(*asked.lock().unwrap(), vec![true]);
}

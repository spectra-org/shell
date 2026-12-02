use std::sync::atomic::{AtomicUsize, Ordering};

use spectra_core::model::Snapshot;
use spectra_core::rt::net::UnixListener;
use spectra_core::rt::sync::broadcast::Receiver;

use super::*;
use std::sync::Arc;

fn cfg(on: bool) -> Config {
    let text = if on {
        "[[accounts]]\nname = \"cloud\"\nurl = \"https://c.invalid\"\n"
    } else {
        "enable = false\n"
    };
    spectra_calendar_core::config::file::parse_calendar_toml(text).unwrap()
}

async fn info(rx: &mut Receiver<Event>, f: impl Fn(&CalendarInfo) -> bool) -> CalendarInfo {
    spectra_core::rt::time::timeout(Duration::from_secs(5), async {
        loop {
            if let Ok(e) = rx.recv().await
                && let Some(i) = e.part::<CalendarInfo>()
                && f(i)
            {
                return (*i).clone();
            }
        }
    })
    .await
    .expect("state.calendar")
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
    let sock = d.path().join("c.sock");
    let listener = UnixListener::bind(&sock).unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: sock.clone(),
            build: Build::default(),
            cfg: cfg(true),
            spawn: Box::new(|| Ok(())),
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
    let mut svc = CalendarInfo {
        enable: true,
        from: "2026-09-01".into(),
        ..Default::default()
    };
    svc.widget.follow_monitors = vec!["DP-1".into()];
    // 106: the accounts page's addresses stay between the service and its app.
    svc.accounts
        .push(spectra_calendar_core::model::CalendarAccountInfo {
            name: "cloud".into(),
            url: "https://c.example/remote.php/dav".into(),
            host: "c.example".into(),
            ..Default::default()
        });
    let state = ServerMsg::State {
        calendar: Box::new(svc),
    };
    w.write_all(protocol::line(&state).as_bytes())
        .await
        .unwrap();
    let i = info(&mut rx, |i| i.from == "2026-09-01").await;
    assert!(i.widget.monitors.is_empty(), "no roles yet");
    assert_eq!(i.accounts[0].name, "cloud");
    assert!(i.accounts[0].url.is_empty() && i.accounts[0].host.is_empty());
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
    let i = info(&mut rx, |i| !i.widget.monitors.is_empty()).await;
    assert_eq!(i.widget.monitors, vec!["DP-2".to_string()]);
    assert_eq!(i.widget.follow_targets, vec!["DP-1".to_string()]);
    // A share starts, then ends: one `host` line each.
    bus.publish(Event::settings("privacy", [("calendar", true.into())]));
    assert_eq!(
        lines.next_line().await.unwrap().unwrap(),
        r#"{"type":"host","sharing":true}"#
    );
    bus.publish(Event::settings("privacy", [("calendar", false.into())]));
    assert_eq!(
        lines.next_line().await.unwrap().unwrap(),
        r#"{"type":"host","sharing":false}"#
    );
}

/// A fresh install (106 fix): the calendar on, no account yet. The
/// service still starts: the window's Add account needs it.
#[spectra_core::rt::test]
async fn starts_the_service_with_no_account_yet() {
    let d = tempfile::tempdir().unwrap();
    let n = Arc::new(AtomicUsize::new(0));
    let n2 = n.clone();
    let t = spectra_core::rt::spawn(run(
        Bus::new(),
        Opts {
            socket: d.path().join("none.sock"),
            build: Build::default(),
            cfg: Config {
                enable: true,
                ..Default::default()
            },
            spawn: Box::new(move || {
                n2.fetch_add(1, Ordering::Relaxed);
                Ok(())
            }),
        },
    ));
    spectra_core::rt::time::sleep(Duration::from_millis(300)).await;
    t.abort();
    assert_eq!(n.load(Ordering::Relaxed), 1);
}

#[spectra_core::rt::test]
async fn starts_the_service_only_while_wanted_and_once_when_missing() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("none.sock");
    for (on, missing, want) in [(false, false, 0), (true, true, 1), (true, false, 2)] {
        let bus = Bus::new();
        let n = Arc::new(AtomicUsize::new(0));
        let n2 = n.clone();
        let t = spectra_core::rt::spawn(run(
            bus.clone(),
            Opts {
                socket: sock.clone(),
                build: Build::default(),
                cfg: cfg(on),
                spawn: Box::new(move || {
                    n2.fetch_add(1, Ordering::Relaxed);
                    if missing {
                        Err(std::io::ErrorKind::NotFound.into())
                    } else {
                        Ok(())
                    }
                }),
            },
        ));
        // At once, then after 1 s (backing off).
        spectra_core::rt::time::sleep(Duration::from_millis(1500)).await;
        t.abort();
        assert_eq!(
            n.load(Ordering::Relaxed),
            want,
            "on {on}, missing {missing}"
        );
    }
}

#[spectra_core::rt::test]
async fn without_a_service_the_config_shows() {
    let d = tempfile::tempdir().unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: d.path().join("none.sock"),
            build: Build::default(),
            cfg: cfg(true),
            spawn: Box::new(|| Ok(())),
        },
    ));
    let i = info(&mut rx, |i| i.enable).await;
    assert!(i.accounts.is_empty());
    assert_eq!(i.widget.view, "agenda");
    bus.publish(Event::settings("privacy", [("calendar", true.into())]));
    let i = info(&mut rx, |i| i.private == "busy").await;
    assert_eq!(i.sharing, "busy");
}

/// A fake service on `sock` for one connection: `hello`, then `bye` when
/// `bye`, then it closes and goes (socket removed).
async fn serve_once(l: UnixListener, sock: &std::path::Path, bye: bool) {
    let (s, _) = l.accept().await.unwrap();
    // The daemon's hello and host first (it writes before it reads).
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

/// 2026-11-22: quit on purpose (`bye`) is not started again; once a
/// service answers again (the CLI, the shell, a restart) and then goes, a
/// new one is started.
#[spectra_core::rt::test]
async fn a_quit_holds_until_a_service_answers_again() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("c.sock");
    let n = Arc::new(AtomicUsize::new(0));
    let n2 = n.clone();
    let first = serve_once(UnixListener::bind(&sock).unwrap(), &sock, true);
    let _t = spectra_core::rt::spawn(run(
        Bus::new(),
        Opts {
            socket: sock.clone(),
            build: Build::default(),
            cfg: cfg(true),
            spawn: Box::new(move || {
                n2.fetch_add(1, Ordering::Relaxed);
                Ok(())
            }),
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
/// `home-manager switch`) is asked to quit and started again at once, its
/// `bye` notwithstanding.
#[spectra_core::rt::test]
async fn another_install_is_restarted() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("c.sock");
    let l = UnixListener::bind(&sock).unwrap();
    let n = Arc::new(AtomicUsize::new(0));
    let n2 = n.clone();
    let bus = Bus::new();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        Opts {
            socket: sock.clone(),
            build: Build {
                exe: "/nix/store/new/bin/.spectra-calendar-wrapped".into(),
                id: "2-2.0".into(),
            },
            cfg: cfg(true),
            spawn: Box::new(move || {
                n2.fetch_add(1, Ordering::Relaxed);
                Ok(())
            }),
        },
    ));
    let (s, _) = l.accept().await.unwrap();
    let mut r = BufReader::new(s.clone()).lines();
    r.next_line().await.unwrap();
    r.next_line().await.unwrap();
    let mut w = s;
    let hello = ServerMsg::Hello {
        version: protocol::VERSION,
        pid: 42,
        build: "1-1.0".into(),
        exe: "/nix/store/old/bin/.spectra-calendar-wrapped".into(),
    };
    w.write_all(protocol::line(&hello).as_bytes())
        .await
        .unwrap();
    let q = spectra_core::rt::time::timeout(Duration::from_secs(5), r.next_line())
        .await
        .expect("a quit")
        .unwrap()
        .unwrap();
    assert_eq!(q, protocol::line(&ClientMsg::Quit).trim_end());
    w.write_all(protocol::line(&ServerMsg::Bye).as_bytes())
        .await
        .unwrap();
    drop((w, r, l));
    std::fs::remove_file(&sock).unwrap();
    spectra_core::rt::time::sleep(Duration::from_millis(600)).await;
    assert_eq!(n.load(Ordering::Relaxed), 1, "started again");
}

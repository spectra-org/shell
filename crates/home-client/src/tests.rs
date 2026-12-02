use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};

use spectra_core::rt::net::UnixListener;

use super::*;

async fn line(r: &mut spectra_core::rt::io::Lines<BufReader<UnixStream>>) -> String {
    spectra_core::rt::time::timeout(Duration::from_secs(5), r.next_line())
        .await
        .expect("a line")
        .unwrap()
        .unwrap()
}

#[spectra_core::rt::test]
async fn starts_the_service_then_tells_it_the_modes() {
    let t = tempfile::tempdir().unwrap();
    let sock = t.path().join("s-home");
    let starts = Arc::new(AtomicUsize::new(0));
    let bus = Bus::new();
    let o = Opts {
        socket: sock.clone(),
        build: Build::default(),
        wanted: true,
        spawn: {
            let starts = starts.clone();
            Box::new(move || {
                starts.fetch_add(1, Ordering::Relaxed);
                Ok(())
            })
        },
    };
    spectra_core::rt::spawn(run(bus.clone(), o));
    for _ in 0..100 {
        if starts.load(Ordering::Relaxed) > 0 {
            break;
        }
        spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
    }
    assert_eq!(starts.load(Ordering::Relaxed), 1);
    bus.publish(Event::ModesChanged(vec![Mode::Sharing]));
    // The "service" comes up.
    let l = UnixListener::bind(&sock).unwrap();
    let (s, _) = l.accept().await.unwrap();
    let mut r = BufReader::new(s).lines();
    assert_eq!(line(&mut r).await, r#"{"type":"hello","client":"spectra"}"#);
    assert_eq!(line(&mut r).await, r#"{"type":"host","modes":["sharing"]}"#);
    bus.publish(Event::ModesChanged(vec![Mode::Gaming, Mode::Locked]));
    assert_eq!(
        line(&mut r).await,
        r#"{"type":"host","modes":["gaming","locked"]}"#
    );
}

/// A fake service for one connection: reads the daemon's two lines, says
/// `hello` (and `bye`), then closes and goes.
async fn serve_once(l: UnixListener, sock: &std::path::Path, bye: bool) {
    let (s, _) = l.accept().await.unwrap();
    let mut r = BufReader::new(s.clone()).lines();
    line(&mut r).await;
    line(&mut r).await;
    let mut w = s;
    let mut out = r#"{"type":"hello","version":1,"pid":1}"#.to_string() + "\n";
    if bye {
        out.push_str("{\"type\":\"bye\"}\n");
    }
    w.write_all(out.as_bytes()).await.unwrap();
    drop((w, r, l));
    std::fs::remove_file(sock).unwrap();
}

/// 2026-11-22: a quit (`bye`) holds until a service answers again; one
/// gone after that is started again.
#[spectra_core::rt::test]
async fn a_quit_holds_until_a_service_answers_again() {
    let t = tempfile::tempdir().unwrap();
    let sock = t.path().join("s-home");
    let starts = Arc::new(AtomicUsize::new(0));
    let first = serve_once(UnixListener::bind(&sock).unwrap(), &sock, true);
    let o = Opts {
        socket: sock.clone(),
        build: Build::default(),
        wanted: true,
        spawn: {
            let starts = starts.clone();
            Box::new(move || {
                starts.fetch_add(1, Ordering::Relaxed);
                Ok(())
            })
        },
    };
    let bus = Bus::new();
    let _t = spectra_core::rt::spawn(run(bus.clone(), o));
    first.await;
    spectra_core::rt::time::sleep(Duration::from_millis(1500)).await;
    assert_eq!(starts.load(Ordering::Relaxed), 0, "quit on purpose");
    serve_once(UnixListener::bind(&sock).unwrap(), &sock, false).await;
    spectra_core::rt::time::sleep(Duration::from_millis(500)).await;
    assert_eq!(starts.load(Ordering::Relaxed), 1, "gone without a quit");
}

#[spectra_core::rt::test]
async fn off_does_nothing() {
    let o = Opts {
        socket: "/nonexistent/s".into(),
        build: Build::default(),
        wanted: false,
        spawn: Box::new(|| panic!("no start while off")),
    };
    run(Bus::new(), o).await.unwrap();
}

/// 108: a service of another install is asked to quit and started again
/// at once, its `bye` notwithstanding; one of our build is left alone.
#[spectra_core::rt::test]
async fn another_install_is_restarted() {
    let t = tempfile::tempdir().unwrap();
    let sock = t.path().join("s-home");
    let l = UnixListener::bind(&sock).unwrap();
    let starts = Arc::new(AtomicUsize::new(0));
    let o = Opts {
        socket: sock.clone(),
        build: Build {
            exe: "/nix/store/new/bin/.spectra-home-wrapped".into(),
            id: "2-2.0".into(),
        },
        wanted: true,
        spawn: {
            let starts = starts.clone();
            Box::new(move || {
                starts.fetch_add(1, Ordering::Relaxed);
                Ok(())
            })
        },
    };
    let bus = Bus::new();
    let _t = spectra_core::rt::spawn(run(bus.clone(), o));
    let (s, _) = l.accept().await.unwrap();
    let mut r = BufReader::new(s.clone()).lines();
    line(&mut r).await;
    line(&mut r).await;
    let mut w = s;
    w.write_all(
        b"{\"type\":\"hello\",\"version\":1,\"pid\":42,\"build\":\"1-1.0\",\"exe\":\"/nix/store/old/bin/.spectra-home-wrapped\"}\n",
    )
    .await
    .unwrap();
    assert_eq!(line(&mut r).await, r#"{"type":"quit"}"#);
    w.write_all(b"{\"type\":\"bye\"}\n").await.unwrap();
    drop((w, r, l));
    std::fs::remove_file(&sock).unwrap();
    spectra_core::rt::time::sleep(Duration::from_millis(800)).await;
    assert_eq!(starts.load(Ordering::Relaxed), 1, "started again");
}

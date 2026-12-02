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

fn counting(starts: &Arc<AtomicUsize>) -> Box<dyn Fn() -> std::io::Result<()> + Send + Sync> {
    let starts = starts.clone();
    Box::new(move || {
        starts.fetch_add(1, Ordering::Relaxed);
        Ok(())
    })
}

/// A fake service for one connection: reads the daemon's `hello`, says
/// `hello` (and `bye`), then closes and goes.
async fn serve_once(l: UnixListener, sock: &std::path::Path, bye: bool) {
    let (s, _) = l.accept().await.unwrap();
    let mut r = BufReader::new(s.clone()).lines();
    assert_eq!(line(&mut r).await, r#"{"type":"hello","client":"spectra"}"#);
    let mut w = s;
    let mut out = r#"{"type":"hello","version":1,"pid":1,"build":""}"#.to_string() + "\n";
    if bye {
        out.push_str("{\"type\":\"bye\"}\n");
    }
    w.write_all(out.as_bytes()).await.unwrap();
    drop((w, r, l));
    std::fs::remove_file(sock).unwrap();
}

/// 2026-11-24 (you): the vault starts with the session: the daemon starts
/// the service at once when none answers, then only says who it is.
#[spectra_core::rt::test]
async fn starts_the_service_at_daemon_start() {
    let t = tempfile::tempdir().unwrap();
    let sock = t.path().join("s-vault");
    let starts = Arc::new(AtomicUsize::new(0));
    let o = Opts {
        socket: sock.clone(),
        wanted: true,
        spawn: counting(&starts),
    };
    let bus = Bus::new();
    spectra_core::rt::spawn(run(bus.clone(), o));
    for _ in 0..100 {
        if starts.load(Ordering::Relaxed) > 0 {
            break;
        }
        spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
    }
    assert_eq!(starts.load(Ordering::Relaxed), 1);
    let l = UnixListener::bind(&sock).unwrap();
    let (s, _) = l.accept().await.unwrap();
    let mut r = BufReader::new(s).lines();
    assert_eq!(line(&mut r).await, r#"{"type":"hello","client":"spectra"}"#);
    // Nothing else is sent: no request for state or items.
    let more = spectra_core::rt::time::timeout(Duration::from_millis(300), r.next_line()).await;
    assert!(more.is_err(), "the daemon asks nothing: {more:?}");
}

/// `spectra-vault quit` holds until a service answers again; one gone
/// without a quit (a crash) is started again.
#[spectra_core::rt::test]
async fn a_quit_holds_until_a_service_answers_again() {
    let t = tempfile::tempdir().unwrap();
    let sock = t.path().join("s-vault");
    let starts = Arc::new(AtomicUsize::new(0));
    let first = serve_once(UnixListener::bind(&sock).unwrap(), &sock, true);
    let o = Opts {
        socket: sock.clone(),
        wanted: true,
        spawn: counting(&starts),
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
        wanted: false,
        spawn: Box::new(|| panic!("no start while off")),
    };
    run(Bus::new(), o).await.unwrap();
}

#[test]
fn lines_are_read_for_their_kind_only() {
    assert!(matches!(seen(r#"{"type":"bye"}"#), Seen::Bye));
    assert!(matches!(
        seen(r#"{"type":"hello","version":1,"pid":2,"build":"x"}"#),
        Seen::Hello
    ));
    assert!(matches!(
        seen(r#"{"type":"state","vault":{"accounts":[]}}"#),
        Seen::Other
    ));
    assert!(matches!(seen("not json"), Seen::Other));
}

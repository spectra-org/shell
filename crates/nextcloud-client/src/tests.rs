use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};

use spectra_core::rt::net::UnixListener;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_nextcloud_core::FolderState;
use spectra_nextcloud_core::model::AccountInfo;

use super::*;

async fn part(rx: &mut Receiver<Event>, f: impl Fn(&NextcloudPart) -> bool) -> NextcloudPart {
    spectra_core::rt::time::timeout(Duration::from_secs(5), async {
        loop {
            if let Ok(e) = rx.recv().await
                && let Some(p) = e.part::<NextcloudPart>()
                && f(p)
            {
                return (*p).clone();
            }
        }
    })
    .await
    .expect("state.nextcloud")
}

fn counter() -> (Arc<AtomicUsize>, Launch) {
    let n = Arc::new(AtomicUsize::new(0));
    let n2 = n.clone();
    (
        n,
        Box::new(move || {
            n2.fetch_add(1, Ordering::SeqCst);
            Ok(())
        }),
    )
}

fn opts(socket: PathBuf, spawn: Launch, open_window: Launch) -> Opts {
    Opts {
        socket,
        wanted: true,
        spawn,
        open_window,
        build: Build::default(),
    }
}

fn folder(name: &str, state: PairState) -> FolderState {
    FolderState {
        id: format!("/home/alice/{name}"),
        name: name.into(),
        local: format!("~/{name}"),
        remote: format!("/{name}"),
        state,
        ..Default::default()
    }
}

fn service_state() -> NextcloudState {
    let mut account = AccountInfo {
        user: "alice".into(),
        ..Default::default()
    };
    account.view.login = "ok".into();
    account.view.url = "https://cloud.example.invalid".into();
    let mut pics = folder("Pictures", PairState::Conflict);
    pics.conflicts = vec![
        "IMG (conflicted copy 2026-12-10 101512).jpg".into(),
        "b (conflicted copy 2026-12-10 101512).jpg".into(),
    ];
    pics.last_sync = Some(100);
    let mut docs = folder("Documents", PairState::Idle);
    docs.last_sync = Some(200);
    let mut vids = folder("Videos", PairState::Paused);
    vids.paused = true;
    NextcloudState {
        state: PairState::Conflict,
        enabled: true,
        account: Some(account),
        signin: None,
        folders: vec![docs, pics, vids, folder("Music", PairState::Error)],
        decorations: String::new(),
    }
}

use spectra_nextcloud_core::{NextcloudState, PairState};

#[test]
fn the_summary_counts_and_names_nothing() {
    let i = NextcloudInfo::of(&service_state());
    assert_eq!(
        i,
        NextcloudInfo {
            connected: true,
            sync: true,
            state: PairState::Conflict,
            account: true,
            signed_in: true,
            signing_in: false,
            folders: 4,
            paused: 1,
            conflicts: 2,
            errors: 1,
            last_sync: Some(200),
        }
    );
    let json = serde_json::to_string(&NextcloudPart(Some(i))).unwrap();
    for private in [
        "alice",
        "Pictures",
        "Documents",
        "conflicted",
        "example",
        "/home",
    ] {
        assert!(!json.contains(private), "{private} in {json}");
    }
    let none = serde_json::to_value(NextcloudPart::default()).unwrap();
    assert!(none.is_null());
}

#[test]
fn no_account_is_signin_and_not_signed_in() {
    let s = NextcloudState {
        state: PairState::Signin,
        ..Default::default()
    };
    let i = NextcloudInfo::of(&s);
    assert!(!i.account && !i.signed_in);
    assert_eq!(serde_json::to_value(&i).unwrap()["state"], "signin");
}

#[spectra_core::rt::test]
async fn mirrors_the_service_as_counts() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("n.sock");
    let listener = UnixListener::bind(&sock).unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (_, spawn) = counter();
    let (_, open) = counter();
    let _t = spectra_core::rt::spawn(run(bus.clone(), opts(sock.clone(), spawn, open)));
    let (s, _) = listener.accept().await.unwrap();
    let mut lines = BufReader::new(s.clone()).lines();
    let mut w = s;
    assert_eq!(
        lines.next_line().await.unwrap().unwrap(),
        r#"{"type":"hello","client":"spectra"}"#
    );
    let state = serde_json::to_string(&ServerMsg::State {
        state: service_state(),
    })
    .unwrap();
    w.write_all(format!("{state}\n").as_bytes()).await.unwrap();
    let p = part(&mut rx, |p| p.0.as_ref().is_some_and(|i| i.connected)).await;
    assert_eq!(p.0.unwrap().conflicts, 2);
    // The service goes: the app is still there, nothing known.
    drop(w);
    drop(lines);
    let p = part(&mut rx, |p| p.0.as_ref().is_some_and(|i| !i.connected)).await;
    assert_eq!(p.0.unwrap(), NextcloudInfo::default());
}

#[spectra_core::rt::test]
async fn off_publishes_nothing_and_starts_nothing() {
    let d = tempfile::tempdir().unwrap();
    let (n, spawn) = counter();
    let (_, open) = counter();
    let mut o = opts(d.path().join("none.sock"), spawn, open);
    o.wanted = false;
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    run(bus.clone(), o).await.unwrap();
    assert_eq!(n.load(Ordering::SeqCst), 0);
    assert!(rx.try_recv().is_err());
}

#[spectra_core::rt::test]
async fn starts_the_service_once_missing_and_holds_after_not_found() {
    let d = tempfile::tempdir().unwrap();
    let n = Arc::new(AtomicUsize::new(0));
    let n2 = n.clone();
    let (_, open) = counter();
    let o = opts(
        d.path().join("none.sock"),
        Box::new(move || {
            n2.fetch_add(1, Ordering::SeqCst);
            Err(std::io::ErrorKind::NotFound.into())
        }),
        open,
    );
    let t = spectra_core::rt::spawn(run(Bus::new(), o));
    spectra_core::rt::time::sleep(Duration::from_millis(1500)).await;
    drop(t);
    assert_eq!(
        n.load(Ordering::SeqCst),
        1,
        "a missing binary is tried once"
    );
}

#[spectra_core::rt::test]
async fn sign_in_opens_the_window_with_or_without_a_service() {
    let d = tempfile::tempdir().unwrap();
    let (_, spawn) = counter();
    let (opened, open) = counter();
    let bus = Bus::new();
    let _t = spectra_core::rt::spawn(run(
        bus.clone(),
        opts(d.path().join("none.sock"), spawn, open),
    ));
    spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
    bus.publish(Event::Client(Daemon::Nextcloud {
        op: NextcloudOp::SignIn,
    }));
    spectra_core::rt::time::timeout(Duration::from_secs(3), async {
        while opened.load(Ordering::SeqCst) == 0 {
            spectra_core::rt::time::sleep(Duration::from_millis(20)).await;
        }
    })
    .await
    .expect("the window opens");
    assert_eq!(opened.load(Ordering::SeqCst), 1);
}

/// A fake service on `sock` for one connection: `hello`, then `bye` when
/// `bye`, then it closes and goes (socket removed).
async fn serve_once(l: UnixListener, sock: &std::path::Path, bye: bool) {
    let (s, _) = l.accept().await.unwrap();
    // The daemon's hello first (it writes before it reads).
    let mut r = BufReader::new(s.clone()).lines();
    r.next_line().await.unwrap();
    let mut w = s;
    let mut out = serde_json::to_string(&ServerMsg::Hello {
        version: protocol::VERSION,
        pid: 1,
        build: String::new(),
    })
    .unwrap();
    out.push('\n');
    if bye {
        out.push_str(&serde_json::to_string(&ServerMsg::Bye).unwrap());
        out.push('\n');
    }
    w.write_all(out.as_bytes()).await.unwrap();
    drop((w, r, l));
    std::fs::remove_file(sock).unwrap();
}

/// Quit on purpose (`bye`, `spectra-nextcloud quit`) is not started again;
/// once a service answers again and then goes, a new one is started.
#[spectra_core::rt::test]
async fn a_quit_holds_until_a_service_answers_again() {
    let d = tempfile::tempdir().unwrap();
    let sock = d.path().join("n.sock");
    let (n, spawn) = counter();
    let (_, open) = counter();
    let first = serve_once(UnixListener::bind(&sock).unwrap(), &sock, true);
    let _t = spectra_core::rt::spawn(run(Bus::new(), opts(sock.clone(), spawn, open)));
    first.await;
    spectra_core::rt::time::sleep(Duration::from_millis(1500)).await;
    assert_eq!(n.load(Ordering::SeqCst), 0, "quit on purpose");
    serve_once(UnixListener::bind(&sock).unwrap(), &sock, false).await;
    spectra_core::rt::time::sleep(Duration::from_millis(500)).await;
    assert_eq!(n.load(Ordering::SeqCst), 1, "gone without a quit");
}

//! The session against a fake fprintd on a private bus (spectra-fprintd's fake).

use std::path::PathBuf;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{EnrollError, EnrollReader, FingerprintEnroll, FingerprintOp};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast;
use spectra_core::rt::time::timeout;

use spectra_fprintd::fake::{Fake, Fprintd, PrivateBus, private_bus};

struct H {
    bus: Bus,
    rx: broadcast::Receiver<Event>,
    fp: Option<Fprintd>,
    dates: PathBuf,
    _pb: PrivateBus,
    _dir: tempfile::TempDir,
}

fn reader(enrolled: &[&str]) -> Fake {
    Fake {
        reader: true,
        enrolled: enrolled.iter().map(|s| s.to_string()).collect(),
        stages: 3,
        ..Default::default()
    }
}

/// The session on a private bus; `fake` None: no fprintd there.
async fn start(fake: Option<Fake>) -> Option<H> {
    let Some(pb) = private_bus() else {
        eprintln!("no dbus-daemon on PATH: skipped");
        return None;
    };
    let fp = match fake {
        Some(f) => Some(Fprintd::start(&pb, f).await),
        None => None,
    };
    let dir = tempfile::tempdir().unwrap();
    let dates = dir.path().join("fingerprints.json");
    let bus = Bus::new();
    let rx = bus.subscribe();
    let addr = pb.address.clone();
    let connect = move || {
        let a = addr.clone();
        async move { zbus::connection::Builder::address(a.as_str()).build().await }
    };
    spectra_core::rt::spawn(crate::session::run(
        bus.clone(),
        bus.subscribe(),
        true,
        dates.clone(),
        connect,
    ));
    Some(H {
        bus,
        rx,
        fp,
        dates,
        _pb: pb,
        _dir: dir,
    })
}

impl H {
    fn send(&self, op: FingerprintOp, finger: Option<&str>) {
        self.bus.publish(Event::Client(ClientMsg::Fingerprint {
            op,
            finger: finger.map(String::from),
        }));
    }

    /// The first published state that `ok` accepts (5 s at most).
    async fn until(&mut self, ok: impl Fn(&FingerprintEnroll) -> bool) -> FingerprintEnroll {
        let wait = async {
            loop {
                if let Ok(ev) = self.rx.recv().await
                    && let Some(s) = ev.part::<FingerprintEnroll>()
                    && ok(s)
                {
                    return s.clone();
                }
            }
        };
        timeout(Duration::from_secs(5), wait)
            .await
            .expect("no such state")
    }

    /// Until the session is idle again (a call finished).
    async fn settled(&mut self) -> FingerprintEnroll {
        self.until(|s| !s.working).await
    }

    fn fp(&self) -> &Fprintd {
        self.fp.as_ref().unwrap()
    }

    /// Lets a signal or a call land.
    async fn quiet(&mut self) {
        while let Ok(Ok(_)) = timeout(Duration::from_millis(150), self.rx.recv()).await {}
    }

    async fn enrolling(&mut self, finger: &str) -> FingerprintEnroll {
        self.send(FingerprintOp::Enroll, Some(finger));
        self.until(|s| !s.working && s.enroll.is_some()).await
    }
}

#[spectra_core::rt::test]
async fn refresh_reads_the_reader_and_fingers_with_dates() {
    let Some(mut h) = start(Some(reader(&["right-thumb", "left-index-finger"]))).await else {
        return;
    };
    std::fs::write(
        &h.dates,
        r#"{"version":1,"added":{"right-thumb":42,"left-ring-finger":7}}"#,
    )
    .unwrap();
    h.send(FingerprintOp::Refresh, None);
    let s = h.until(|s| s.rev == 1).await;
    assert_eq!(s.reader, EnrollReader::Ready);
    assert_eq!(s.device, "Fake Prometheus");
    assert_eq!(s.scan_type, "press");
    let f: Vec<_> = s
        .fingers
        .iter()
        .map(|f| (f.finger.as_str(), f.added))
        .collect();
    assert_eq!(f, [("right-thumb", Some(42)), ("left-index-finger", None)]);
    // A finger removed elsewhere loses its date.
    let kept = std::fs::read_to_string(&h.dates).unwrap();
    assert!(!kept.contains("left-ring-finger"), "{kept}");
    assert!(!h.fp().calls().iter().any(|c| c.starts_with("claim")));
}

/// Settings shows Fingerprints only with a reader: the session asks at
/// start, without a message from the page and without claiming.
#[spectra_core::rt::test]
async fn the_reader_is_asked_at_start() {
    let Some(mut h) = start(Some(reader(&["right-thumb"]))).await else {
        return;
    };
    let s = h.until(|s| s.reader != EnrollReader::Unknown).await;
    assert_eq!(
        (s.reader, s.device.as_str()),
        (EnrollReader::Ready, "Fake Prometheus")
    );
    assert!(h.fp().calls().is_empty(), "{:?}", h.fp().calls());
    let Some(mut h) = start(Some(Fake::default())).await else {
        return;
    };
    assert_eq!(
        h.until(|s| s.reader != EnrollReader::Unknown).await.reader,
        EnrollReader::None
    );
    let Some(mut h) = start(None).await else {
        return;
    };
    assert_eq!(
        h.until(|s| s.reader != EnrollReader::Unknown).await.reader,
        EnrollReader::NoFprintd
    );
}

#[spectra_core::rt::test]
async fn no_reader_and_no_fprintd() {
    let Some(mut h) = start(Some(Fake::default())).await else {
        return;
    };
    h.send(FingerprintOp::Refresh, None);
    assert_eq!(h.until(|s| s.rev == 1).await.reader, EnrollReader::None);
    let Some(mut h) = start(None).await else {
        return;
    };
    h.send(FingerprintOp::Refresh, None);
    assert_eq!(
        h.until(|s| s.rev == 1).await.reader,
        EnrollReader::NoFprintd
    );
    // Enrolling without fprintd ends at once, nothing held.
    h.send(FingerprintOp::Enroll, Some("right-thumb"));
    let s = h.until(|s| !s.working && s.enroll.is_none()).await;
    assert_eq!(s.reader, EnrollReader::NoFprintd);
}

#[spectra_core::rt::test]
async fn an_enroll_from_start_to_done() {
    let Some(mut h) = start(Some(reader(&[]))).await else {
        return;
    };
    let s = h.enrolling("right-index-finger").await;
    let p = s.enroll.unwrap();
    assert_eq!((p.stage, p.stages, s.error), (0, 3, None));
    h.fp().status("enroll-stage-passed", false).await;
    let s = h
        .until(|s| s.enroll.as_ref().is_some_and(|p| p.stage == 1))
        .await;
    assert_eq!(s.enroll.unwrap().hint, "stage-passed");
    h.fp().status("enroll-finger-not-centered", false).await;
    let s = h
        .until(|s| s.enroll.as_ref().is_some_and(|p| p.hints == 2))
        .await;
    let p = s.enroll.unwrap();
    assert_eq!((p.stage, p.hint.as_str()), (1, "finger-not-centered"));
    h.fp().status("enroll-stage-passed", false).await;
    h.fp().fake.lock().unwrap().enrolled = vec!["right-index-finger".into()];
    h.fp().status("enroll-completed", true).await;
    let s = h.until(|s| s.enroll.as_ref().is_some_and(|p| p.done)).await;
    assert_eq!(s.enroll.as_ref().unwrap().stage, 3);
    assert_eq!(s.fingers.len(), 1);
    assert!(s.fingers[0].added.is_some());
    assert_eq!(
        h.fp().calls(),
        [
            "claim ",
            "enroll right-index-finger",
            "stop",
            "release",
            "list "
        ]
    );
    assert!(!h.fp().fake.lock().unwrap().claimed);
}

#[spectra_core::rt::test]
async fn the_daemon_waits_for_the_release() {
    let Some(mut h) = start(Some(reader(&[]))).await else {
        return;
    };
    let mut held = h.bus.subscribe();
    h.enrolling("left-thumb").await;
    h.bus.publish(Event::Flush);
    let mut seen = Vec::new();
    while let Ok(Ok(ev)) = timeout(Duration::from_secs(2), held.recv()).await {
        if let Event::FlushHold(b) = ev {
            seen.push(b);
            if !b {
                break;
            }
        }
    }
    assert_eq!(seen, [true, false]);
    assert!(!h.fp().fake.lock().unwrap().claimed);
    assert_eq!(h.fp().calls()[2..], ["stop", "release"]);
}

#[spectra_core::rt::test]
async fn busy_and_permission() {
    let Some(mut h) = start(Some(reader(&[]))).await else {
        return;
    };
    h.fp().fake.lock().unwrap().claim_error = Some("AlreadyInUse");
    let s = h.enrolling("left-thumb").await;
    assert_eq!(s.error, Some(EnrollError::Busy));
    h.fp().fake.lock().unwrap().enroll_error = Some("PermissionDenied");
    let s = h.enrolling("left-thumb").await;
    assert_eq!(s.error, Some(EnrollError::Permission));
    // The claim that worked is given back.
    assert!(!h.fp().fake.lock().unwrap().claimed);
    assert_eq!(
        h.fp().calls(),
        ["claim ", "claim ", "enroll left-thumb", "release"]
    );
    // Try again: a fresh start clears the error.
    let s = h.enrolling("left-thumb").await;
    assert_eq!(s.error, None);
}

#[spectra_core::rt::test]
async fn a_duplicate_ends_and_releases() {
    let Some(mut h) = start(Some(reader(&["right-thumb"]))).await else {
        return;
    };
    h.enrolling("left-thumb").await;
    h.fp().status("enroll-stage-passed", false).await;
    h.fp().status("enroll-duplicate", true).await;
    let s = h.until(|s| s.error.is_some()).await;
    assert_eq!(s.error, Some(EnrollError::Duplicate));
    assert_eq!(s.enroll.unwrap().stage, 0);
    h.quiet().await;
    assert!(!h.fp().fake.lock().unwrap().claimed);
    // Later signals of the reader change nothing.
    h.fp().status("enroll-stage-passed", false).await;
    h.quiet().await;
    assert_eq!(h.fp().calls().last().unwrap(), "release");
}

#[spectra_core::rt::test]
async fn stop_close_and_the_lock_release() {
    let Some(mut h) = start(Some(reader(&[]))).await else {
        return;
    };
    h.enrolling("left-thumb").await;
    h.send(FingerprintOp::Stop, None);
    let s = h.until(|s| s.enroll.is_none()).await;
    assert_eq!(s.error, None);
    assert!(!h.fp().fake.lock().unwrap().claimed);

    h.enrolling("left-thumb").await;
    h.send(FingerprintOp::Close, None);
    h.until(|s| s.enroll.is_none()).await;
    assert!(!h.fp().fake.lock().unwrap().claimed);

    h.enrolling("left-thumb").await;
    h.bus.publish(Event::LockChanged(true));
    h.until(|s| s.enroll.is_none()).await;
    assert!(!h.fp().fake.lock().unwrap().claimed);
    // Not while locked.
    let before = h.fp().calls().len();
    h.send(FingerprintOp::Enroll, Some("left-thumb"));
    h.send(FingerprintOp::Delete, Some("left-thumb"));
    h.quiet().await;
    assert_eq!(h.fp().calls().len(), before);
    h.bus.publish(Event::LockChanged(false));
    let s = h.enrolling("left-thumb").await;
    assert!(s.enroll.is_some() && s.error.is_none());
}

#[spectra_core::rt::test]
async fn delete_one_and_all() {
    let Some(mut h) = start(Some(reader(&["right-thumb", "left-thumb"]))).await else {
        return;
    };
    std::fs::write(&h.dates, r#"{"version":1,"added":{"right-thumb":42}}"#).unwrap();
    h.send(FingerprintOp::Delete, Some("right-thumb"));
    h.until(|s| s.working).await;
    let s = h.settled().await;
    let names: Vec<_> = s.fingers.iter().map(|f| f.finger.as_str()).collect();
    assert_eq!(names, ["left-thumb"]);
    assert!(
        !std::fs::read_to_string(&h.dates)
            .unwrap()
            .contains("right-thumb")
    );
    h.send(FingerprintOp::DeleteAll, None);
    h.until(|s| s.working).await;
    let s = h.settled().await;
    assert!(s.fingers.is_empty());
    assert_eq!(
        h.fp().calls(),
        [
            "claim ",
            "delete right-thumb",
            "release",
            "list ",
            "claim ",
            "delete all",
            "release",
            "list "
        ]
    );
}

#[spectra_core::rt::test]
async fn only_the_ten_fingers() {
    let Some(mut h) = start(Some(reader(&[]))).await else {
        return;
    };
    h.send(FingerprintOp::Enroll, Some("any"));
    h.send(FingerprintOp::Delete, Some("../x"));
    h.send(FingerprintOp::Open, Some("nose"));
    let s = h.until(|s| s.open == 1).await;
    assert_eq!(s.open_finger, None);
    h.send(FingerprintOp::Open, Some("right-thumb"));
    let s = h.until(|s| s.open == 2).await;
    assert_eq!(s.open_finger.as_deref(), Some("right-thumb"));
    assert!(h.fp().calls().is_empty());
}

#[spectra_core::rt::test]
async fn off_publishes_and_never_connects() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let dir = tempfile::tempdir().unwrap();
    crate::session::run(
        bus.clone(),
        bus.subscribe(),
        false,
        dir.path().join("f.json"),
        || async { panic!("connected while off") },
    )
    .await
    .unwrap();
    let ev = rx.recv().await.unwrap();
    assert!(!ev.part::<FingerprintEnroll>().unwrap().enable);
}

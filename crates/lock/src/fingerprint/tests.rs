use super::*;
use spectra_core::rt::sync::broadcast;
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};

/// The `LockFingerprint` states published, until 100 ms of quiet.
async fn drain(rx: &mut broadcast::Receiver<Event>) -> Vec<LockFingerprint> {
    let mut out = Vec::new();
    while let Ok(Ok(ev)) = timeout(Duration::from_millis(100), rx.recv()).await {
        if let Some(f) = ev.part::<LockFingerprint>() {
            out.push(*f);
        }
    }
    out
}

fn fp(reader: FingerprintReader, lid_closed: bool) -> LockFingerprint {
    LockFingerprint {
        reader,
        lid_closed,
        ..Default::default()
    }
}

/// Answers from `answers` in turn (the last one repeats); counts calls.
fn fake(answers: Vec<Probe>) -> (impl Fn() -> std::future::Ready<Probe>, Arc<AtomicUsize>) {
    let calls = Arc::new(AtomicUsize::new(0));
    let c = calls.clone();
    let f = move || {
        let n = c.fetch_add(1, Ordering::SeqCst);
        std::future::ready(answers[n.min(answers.len() - 1)])
    };
    (f, calls)
}

fn no_watches() -> std::future::Ready<Watches> {
    std::future::ready(Watches::default())
}

#[spectra_core::rt::test(paused)]
async fn off_publishes_off_and_never_asks() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, calls) = fake(vec![Probe::Ready]);
    run(bus.clone(), FingerprintMode::Off, probe, no_watches())
        .await
        .unwrap();
    assert_eq!(
        drain(&mut rx).await,
        vec![fp(FingerprintReader::Off, false)]
    );
    assert_eq!(calls.load(Ordering::SeqCst), 0);
}

#[test]
fn probe_maps_to_reader() {
    assert_eq!(Probe::Ready.reader(), FingerprintReader::Available);
    assert_eq!(Probe::NoReader.reader(), FingerprintReader::Unavailable);
    assert_eq!(Probe::NoFinger.reader(), FingerprintReader::Unavailable);
    assert_eq!(Probe::Failed.reader(), FingerprintReader::Unknown);
}

#[test]
fn fprintd_errors_classify() {
    use fprintd::classify_name;
    assert_eq!(
        classify_name("net.reactivated.Fprint.Error.NoEnrolledPrints"),
        Probe::NoFinger
    );
    assert_eq!(
        classify_name("net.reactivated.Fprint.Error.NoSuchDevice"),
        Probe::NoReader
    );
    assert_eq!(
        classify_name("org.freedesktop.DBus.Error.ServiceUnknown"),
        Probe::NoReader
    );
    assert_eq!(
        classify_name("net.reactivated.Fprint.Error.PermissionDenied"),
        Probe::Failed
    );
}

// Unknown until fprintd answered, then its answer; asked again at each
// lock, so a finger enrolled meanwhile counts.
#[spectra_core::rt::test(paused)]
async fn auto_probes_at_start_and_each_lock() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, calls) = fake(vec![Probe::NoFinger, Probe::Ready]);
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, no_watches()));
    assert_eq!(
        drain(&mut rx).await,
        vec![
            fp(FingerprintReader::Unknown, false),
            fp(FingerprintReader::Unavailable, false)
        ]
    );
    bus.publish(Event::LockChanged(false));
    assert!(drain(&mut rx).await.is_empty());
    bus.publish(Event::LockChanged(true));
    assert_eq!(
        drain(&mut rx).await,
        vec![fp(FingerprintReader::Available, false)]
    );
    // Same answer: nothing new published.
    bus.publish(Event::LockChanged(true));
    assert!(drain(&mut rx).await.is_empty());
    assert_eq!(calls.load(Ordering::SeqCst), 3);
}

// A hung fprintd (or system bus) is `unknown` after the wait, never a stall.
#[spectra_core::rt::test(paused)]
async fn hung_probe_is_unknown() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let probe = || std::future::pending::<Probe>();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, no_watches()));
    spectra_core::rt::time::sleep(PROBE_WAIT + Duration::from_millis(10)).await;
    assert_eq!(
        drain(&mut rx).await,
        vec![fp(FingerprintReader::Unknown, false)]
    );
}

#[spectra_core::rt::test(paused)]
async fn lid_changes_are_published() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, _) = fake(vec![Probe::Ready]);
    let (tx, lid_rx) = mpsc::channel(4);
    tx.send(true).await.unwrap();
    spectra_core::rt::spawn(run(
        bus.clone(),
        FingerprintMode::Auto,
        probe,
        std::future::ready(Watches {
            lid: Some(lid_rx),
            readings: None,
        }),
    ));
    assert_eq!(
        drain(&mut rx).await,
        vec![
            fp(FingerprintReader::Unknown, false),
            fp(FingerprintReader::Available, false),
            fp(FingerprintReader::Available, true)
        ]
    );
    tx.send(false).await.unwrap();
    assert_eq!(
        drain(&mut rx).await,
        vec![fp(FingerprintReader::Available, false)]
    );
    // logind gone: the last state stays.
    drop(tx);
    assert!(drain(&mut rx).await.is_empty());
}

// The reader's signals: a finger on it, and each no-match counted (the
// shell takes the difference per conversation).
#[spectra_core::rt::test(paused)]
async fn readings_are_published() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, _) = fake(vec![Probe::Ready]);
    let (tx, readings) = mpsc::channel(8);
    spectra_core::rt::spawn(run(
        bus.clone(),
        FingerprintMode::Auto,
        probe,
        std::future::ready(Watches {
            lid: None,
            readings: Some(readings),
        }),
    ));
    drain(&mut rx).await;
    tx.send(Reading::Present(true)).await.unwrap();
    tx.send(Reading::Present(false)).await.unwrap();
    tx.send(Reading::NoMatch).await.unwrap();
    tx.send(Reading::NoMatch).await.unwrap();
    let got = drain(&mut rx).await;
    assert_eq!(
        got.iter()
            .map(|f| (f.finger_present, f.no_matches))
            .collect::<Vec<_>>(),
        vec![(true, 0), (false, 0), (false, 1), (false, 2)]
    );
}

// The shell's screens-off idle report rests the reader.
#[spectra_core::rt::test(paused)]
async fn screens_off_follows_the_idle_report() {
    use spectra_core::model::IdleStage;
    use spectra_core::protocol::ClientMsg;
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, _) = fake(vec![Probe::Ready]);
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, no_watches()));
    drain(&mut rx).await;
    let idle = |stage, idle| Event::Client(ClientMsg::Idle { stage, idle });
    bus.publish(idle(IdleStage::Lock, true));
    assert!(drain(&mut rx).await.is_empty());
    bus.publish(idle(IdleStage::ScreensOff, true));
    let got = drain(&mut rx).await;
    assert_eq!(
        got.iter().map(|f| f.screens_off).collect::<Vec<_>>(),
        vec![true]
    );
    bus.publish(idle(IdleStage::ScreensOff, false));
    let got = drain(&mut rx).await;
    assert_eq!(
        got.iter().map(|f| f.screens_off).collect::<Vec<_>>(),
        vec![false]
    );
}

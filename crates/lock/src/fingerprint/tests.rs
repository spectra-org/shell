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
            ..Default::default()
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
            readings: Some(readings),
            ..Default::default()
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

/// The test's ends of the sleep, fprintd and reader streams.
struct Feeds {
    sleep: mpsc::Sender<bool>,
    fprintd: mpsc::Sender<bool>,
    readings: mpsc::Sender<Reading>,
}

fn feeds() -> (Feeds, std::future::Ready<Watches>) {
    let (sleep, s) = mpsc::channel(4);
    let (fprintd, f) = mpsc::channel(4);
    let (readings, r) = mpsc::channel(8);
    let w = Watches {
        sleep: Some(s),
        fprintd: Some(f),
        readings: Some(r),
        ..Default::default()
    };
    (
        Feeds {
            sleep,
            fprintd,
            readings,
        },
        std::future::ready(w),
    )
}

async fn locked(bus: &Bus, rx: &mut broadcast::Receiver<Event>) {
    bus.publish(Event::LockChanged(true));
    drain(rx).await;
}

async fn wait(s: u64) {
    spectra_core::rt::time::sleep(Duration::from_secs(s)).await;
}

async fn pause(d: Duration) {
    spectra_core::rt::time::sleep(d).await;
}

// Going to sleep stops the reader before fprintd suspends it; the wake
// gives it back.
#[spectra_core::rt::test(paused)]
async fn sleep_is_published_until_the_wake() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, _) = fake(vec![Probe::Ready]);
    let (f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    f.sleep.send(true).await.unwrap();
    let got = drain(&mut rx).await;
    assert_eq!(
        got.iter().map(|s| s.sleeping).collect::<Vec<_>>(),
        vec![true]
    );
    f.sleep.send(false).await.unwrap();
    let got = drain(&mut rx).await;
    assert_eq!(got.last().map(|s| s.sleeping), Some(false));
}

// A lost wake (no PrepareForSleep(false)) never keeps the reader off: the
// clock stands still while the machine sleeps, so a long "sleep" is none.
#[spectra_core::rt::test(paused)]
async fn a_lost_wake_ends_by_itself() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, _) = fake(vec![Probe::Ready]);
    let (f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    f.sleep.send(true).await.unwrap();
    drain(&mut rx).await;
    wait(SLEEP_MAX.as_secs() + 1).await;
    let got = drain(&mut rx).await;
    assert_eq!(got.last().map(|s| s.sleeping), Some(false));
}

// After a wake the reader is often missing for a while (re-plugged, or
// fprintd still resuming it): the daemon asks again with a growing pause
// and, once it answers, rearms the shell.
#[spectra_core::rt::test(paused)]
async fn a_wake_asks_again_until_the_reader_is_back() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, calls) = fake(vec![
        Probe::Ready,
        Probe::Ready,
        Probe::NoReader,
        Probe::NoReader,
        Probe::Ready,
    ]);
    let (f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    locked(&bus, &mut rx).await;
    f.sleep.send(true).await.unwrap();
    drain(&mut rx).await;
    f.sleep.send(false).await.unwrap();
    let got = drain(&mut rx).await;
    assert_eq!(got.last().unwrap().reader, FingerprintReader::Unavailable);
    assert!(!got.last().unwrap().sleeping);
    pause(RETRY[0]).await;
    drain(&mut rx).await;
    assert_eq!(calls.load(Ordering::SeqCst), 4);
    pause(RETRY[1]).await;
    let got = drain(&mut rx).await;
    let last = got.last().unwrap();
    assert_eq!(last.reader, FingerprintReader::Available);
    assert_eq!(last.rearm, 1);
    // Back: no more asking.
    wait(60).await;
    drain(&mut rx).await;
    assert_eq!(calls.load(Ordering::SeqCst), 5);
}

// A reader that stays away is asked a few times, then left until the next
// lock or wake.
#[spectra_core::rt::test(paused)]
async fn the_asking_after_a_wake_ends() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, calls) = fake(vec![Probe::Ready, Probe::Ready, Probe::NoReader]);
    let (f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    locked(&bus, &mut rx).await;
    f.sleep.send(true).await.unwrap();
    f.sleep.send(false).await.unwrap();
    pause(RETRY.iter().sum::<Duration>() + Duration::from_secs(120)).await;
    drain(&mut rx).await;
    assert_eq!(calls.load(Ordering::SeqCst), 2 + 1 + RETRY.len());
}

// Unlocked, a wake asks nothing: the next lock asks anyway.
#[spectra_core::rt::test(paused)]
async fn a_wake_while_unlocked_asks_nothing() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, calls) = fake(vec![Probe::Ready]);
    let (f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    f.sleep.send(true).await.unwrap();
    f.sleep.send(false).await.unwrap();
    wait(60).await;
    drain(&mut rx).await;
    assert_eq!(calls.load(Ordering::SeqCst), 1);
}

// A machine without a reader is never asked again and again.
#[spectra_core::rt::test(paused)]
async fn no_reader_is_not_asked_again() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, calls) = fake(vec![Probe::NoReader]);
    let (_f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    locked(&bus, &mut rx).await;
    wait(120).await;
    drain(&mut rx).await;
    assert_eq!(calls.load(Ordering::SeqCst), 2);
}

// The reader was there and is missing at a lock (a lock right at a wake):
// asked again until it is back.
#[spectra_core::rt::test(paused)]
async fn a_reader_missing_at_a_lock_is_asked_again() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, _) = fake(vec![Probe::Ready, Probe::NoReader, Probe::Ready]);
    let (_f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    bus.publish(Event::LockChanged(true));
    let got = drain(&mut rx).await;
    assert_eq!(got.last().unwrap().reader, FingerprintReader::Unavailable);
    pause(RETRY[0]).await;
    let got = drain(&mut rx).await;
    assert_eq!(got.last().unwrap().reader, FingerprintReader::Available);
    assert_eq!(got.last().unwrap().rearm, 1);
}

// fprintd restarted (an update, a crash, its idle exit and a new start):
// the shell's conversation ended with it; while locked the daemon asks
// again and rearms the shell. Its leaving alone changes nothing.
#[spectra_core::rt::test(paused)]
async fn an_fprintd_restart_rearms() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, calls) = fake(vec![Probe::Ready]);
    let (f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    // Unlocked: nothing.
    f.fprintd.send(true).await.unwrap();
    assert!(drain(&mut rx).await.is_empty());
    locked(&bus, &mut rx).await;
    f.fprintd.send(false).await.unwrap();
    assert!(drain(&mut rx).await.is_empty());
    f.fprintd.send(true).await.unwrap();
    let got = drain(&mut rx).await;
    assert_eq!(got.last().unwrap().rearm, 1);
    assert_eq!(calls.load(Ordering::SeqCst), 3);
}

// `verify-disconnected` or `verify-unknown-error`: the reader went away
// under a conversation; asked again, rearmed once it answers.
#[spectra_core::rt::test(paused)]
async fn a_lost_reader_is_asked_again() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, calls) = fake(vec![
        Probe::Ready,
        Probe::Ready,
        Probe::NoReader,
        Probe::Ready,
    ]);
    let (f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    locked(&bus, &mut rx).await;
    f.readings.send(Reading::Lost).await.unwrap();
    let got = drain(&mut rx).await;
    assert_eq!(got.last().unwrap().reader, FingerprintReader::Unavailable);
    pause(RETRY[0]).await;
    let got = drain(&mut rx).await;
    assert_eq!(got.last().unwrap().reader, FingerprintReader::Available);
    assert_eq!(got.last().unwrap().rearm, 1);
    assert_eq!(calls.load(Ordering::SeqCst), 4);
}

#[test]
fn verify_results_map_to_readings() {
    use fprintd::reading_of;
    assert_eq!(reading_of("verify-no-match"), Some(Reading::NoMatch));
    assert_eq!(reading_of("verify-disconnected"), Some(Reading::Lost));
    assert_eq!(reading_of("verify-unknown-error"), Some(Reading::Lost));
    assert_eq!(reading_of("verify-match"), None);
    assert_eq!(reading_of("verify-retry-scan"), None);
}

/// The adapter against spectra-fprintd's fake on a private bus.
mod adapter {
    use super::*;
    use spectra_fprintd::fake::{Fake, Fprintd, private_bus};

    async fn recv<T>(r: &mut mpsc::Receiver<T>) -> Option<T> {
        timeout(Duration::from_secs(2), r.recv())
            .await
            .ok()
            .flatten()
    }

    // A resume re-plugs the reader: gone a while, then back at a new path;
    // the probe asks for the default reader each time and the signals are
    // followed at the new path.
    #[spectra_core::rt::test]
    async fn a_reader_back_at_a_new_path() {
        let Some(pb) = private_bus() else {
            eprintln!("no dbus-daemon on PATH: skipped");
            return;
        };
        let fake = Fake {
            reader: true,
            enrolled: vec!["right-index-finger".into()],
            ..Default::default()
        };
        let fp = Fprintd::start(&pb, fake).await;
        let conn = zbus::connection::Builder::address(pb.address.as_str())
            .build()
            .await
            .unwrap();
        let mut readings = fprintd::watch_on(&conn).await.unwrap();
        assert_eq!(fprintd::probe_on(&conn).await, Probe::Ready);
        fp.verify_status("verify-disconnected", true).await;
        assert_eq!(recv(&mut readings).await, Some(Reading::Lost));
        fp.replug(false).await;
        assert_eq!(fprintd::probe_on(&conn).await, Probe::NoReader);
        fp.replug(true).await;
        assert_eq!(fprintd::probe_on(&conn).await, Probe::Ready);
        fp.verify_status("verify-no-match", false).await;
        assert_eq!(recv(&mut readings).await, Some(Reading::NoMatch));
    }

    // fprintd stops and starts again: seen as gone, then back; the probe
    // finds it (and its reader at the next path).
    #[spectra_core::rt::test]
    async fn fprintd_restarts() {
        let Some(pb) = private_bus() else {
            eprintln!("no dbus-daemon on PATH: skipped");
            return;
        };
        let fake = Fake {
            reader: true,
            enrolled: vec!["right-index-finger".into()],
            ..Default::default()
        };
        let mut fp = Fprintd::start(&pb, fake).await;
        let conn = zbus::connection::Builder::address(pb.address.as_str())
            .build()
            .await
            .unwrap();
        let mut presence = fprintd::presence_on(&conn).await.unwrap();
        let mut readings = fprintd::watch_on(&conn).await.unwrap();
        fp.running(false).await;
        assert_eq!(recv(&mut presence).await, Some(false));
        assert_eq!(fprintd::probe_on(&conn).await, Probe::NoReader);
        fp.running(true).await;
        assert_eq!(recv(&mut presence).await, Some(true));
        assert_eq!(fprintd::probe_on(&conn).await, Probe::Ready);
        fp.verify_status("verify-unknown-error", true).await;
        assert_eq!(recv(&mut readings).await, Some(Reading::Lost));
    }
}

/// How many `WakeScreens` were published, until 100 ms of quiet.
async fn wakes(rx: &mut broadcast::Receiver<Event>) -> usize {
    let mut n = 0;
    while let Ok(Ok(ev)) = timeout(Duration::from_millis(100), rx.recv()).await {
        if matches!(ev, Event::WakeScreens) {
            n += 1;
        }
    }
    n
}

// The reader runs with the screens off: a no-match then wakes them so the
// user sees it (a match unlocks, and the unlock wakes them: crates/idle).
// Screens on, or not locked: nothing to wake.
#[spectra_core::rt::test(paused)]
async fn a_no_match_with_the_screens_off_wakes_them() {
    use spectra_core::model::IdleStage;
    use spectra_core::protocol::ClientMsg;
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let (probe, _) = fake(vec![Probe::Ready]);
    let (f, w) = feeds();
    spectra_core::rt::spawn(run(bus.clone(), FingerprintMode::Auto, probe, w));
    drain(&mut rx).await;
    let off = |idle| {
        Event::Client(ClientMsg::Idle {
            stage: IdleStage::ScreensOff,
            idle,
        })
    };
    bus.publish(off(true));
    drain(&mut rx).await;
    f.readings.send(Reading::NoMatch).await.unwrap();
    assert_eq!(wakes(&mut rx).await, 0, "unlocked");
    locked(&bus, &mut rx).await;
    f.readings.send(Reading::NoMatch).await.unwrap();
    assert_eq!(wakes(&mut rx).await, 1);
    bus.publish(off(false));
    drain(&mut rx).await;
    f.readings.send(Reading::NoMatch).await.unwrap();
    assert_eq!(wakes(&mut rx).await, 0, "screens on");
}

// After a wake the reader is asked for again quickly: fprintd resumes it
// within a second or so, and the finger should be ready about then.
#[test]
fn a_wake_asks_again_quickly() {
    assert!(RETRY[0] <= Duration::from_millis(250), "{RETRY:?}");
    assert!(RETRY[..3].iter().sum::<Duration>() <= Duration::from_secs(2));
    assert!(RETRY.iter().sum::<Duration>() >= Duration::from_secs(30));
}

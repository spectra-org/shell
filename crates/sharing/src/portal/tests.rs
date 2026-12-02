use std::sync::Arc;
use std::sync::atomic::{AtomicU32, Ordering};

use spectra_core::bus::{Bus, Event};
use spectra_core::model::CastKind;
use spectra_core::rt::time::{Duration, sleep};

use super::{pw_dump, watch_with};
use crate::{Config, run};

/// A real share log as a fixture: its Hyprland lines
/// (window start/stop with their times) replayed while xdph streams; the
/// share must hold through every idle stop.
#[spectra_core::rt::test(paused)]
async fn replays_the_real_log_file() {
    let log = include_str!("../../tests/fixtures/share-debug-2026-11-23.log");
    let steps: Vec<(u64, bool)> = log
        .lines()
        .filter_map(|l| {
            let rest = l.strip_prefix("share-debug: +")?;
            let (t, rest) = rest.split_once(" ms hyprland window ")?;
            Some((t.parse().ok()?, rest.starts_with("start")))
        })
        .collect();
    assert_eq!(
        steps,
        vec![(0, true), (770, false), (1292, true), (6756, false)]
    );
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    spectra_core::rt::spawn(run(bus.clone(), Config::default()));
    spectra_core::rt::spawn(watch_with(bus.clone(), || async { Some(1) }));
    sleep(ms(10)).await;
    let mut at = 0;
    for (t, on) in steps {
        sleep(ms(t - at)).await;
        at = t;
        win(&bus, on);
    }
    sleep(ms(60_000)).await;
    while let Ok(ev) = rx.try_recv() {
        assert!(
            !matches!(ev, Event::SharingChanged(None) | Event::ShareHold(false)),
            "ended: {ev:?}"
        );
    }
}

fn ms(n: u64) -> Duration {
    Duration::from_millis(n)
}

fn win(bus: &Bus, on: bool) {
    bus.publish(Event::Screencast {
        on,
        kind: CastKind::Window,
        monitor: None,
        workspace: None,
        window: Some("0x62c6ad219470".into()),
    });
}

/// A real log (one window shared, then
/// still), replayed with the sharing state and this watcher; the portal is a
/// fake whose `pw-dump` is the fixture while the stream runs.
#[spectra_core::rt::test(paused)]
async fn real_log_keeps_sharing_until_the_stream_goes() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let streaming = Arc::new(AtomicU32::new(0));
    let fixture = include_str!("../../tests/fixtures/pw-dump-sharing.json");
    let idle = r#"[{"id":73,"type":"PipeWire:Interface:Node","info":{"props":{"media.class":"Video/Source","node.name":"v4l2_input","client.id":35}}}]"#;
    let s = streaming.clone();
    let probe = move || {
        let on = s.load(Ordering::SeqCst) > 0;
        async move { pw_dump::count(if on { fixture } else { idle }).map(|n| n.min(1)) }
    };
    spectra_core::rt::spawn(run(bus.clone(), Config::default()));
    spectra_core::rt::spawn(watch_with(bus.clone(), probe));
    sleep(ms(10)).await;

    // +0: the share starts (xdph's stream, then Hyprland's start).
    streaming.store(1, Ordering::SeqCst);
    win(&bus, true);
    // +770 ms: still window, Hyprland's idle stop.
    sleep(ms(770)).await;
    win(&bus, false);
    // +1292 ms: a frame, start again.
    sleep(ms(522)).await;
    win(&bus, true);
    // +6756 ms: still again, and it stays still for a minute.
    sleep(ms(5464)).await;
    win(&bus, false);
    sleep(ms(60_000)).await;

    let mut ended = false;
    let mut last = None;
    while let Ok(ev) = rx.try_recv() {
        match ev {
            Event::SharingChanged(None) => ended = true,
            Event::SharingChanged(Some(s)) => last = Some(s),
            Event::ShareHold(false) => ended = true,
            _ => {}
        }
    }
    assert!(!ended, "the share ended while xdph still streamed");
    assert_eq!(
        last.expect("sharing").windows,
        vec!["0x62c6ad219470".to_string()]
    );

    // The app stops sharing while the window is still: no Hyprland event,
    // the stream goes; the next count ends it.
    streaming.store(0, Ordering::SeqCst);
    sleep(ms(5000)).await;
    let mut ended = false;
    while let Ok(ev) = rx.try_recv() {
        if let Event::SharingChanged(None) = ev {
            ended = true;
        }
    }
    assert!(ended, "the share never ended");
}

/// Without pw-dump nothing waits: a stop ends the share at once.
#[spectra_core::rt::test(paused)]
async fn no_pw_dump_keeps_the_old_behaviour() {
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    spectra_core::rt::spawn(run(bus.clone(), Config::default()));
    spectra_core::rt::spawn(watch_with(bus.clone(), || async { None }));
    sleep(ms(10)).await;
    win(&bus, true);
    sleep(ms(2100)).await;
    win(&bus, false);
    sleep(ms(2100)).await;
    let mut ended = false;
    while let Ok(ev) = rx.try_recv() {
        if let Event::SharingChanged(None) = ev {
            ended = true;
        }
    }
    assert!(ended);
}

/// pw-dump runs only while a stop waits for its count (from a
/// stop until the next start), not every second of a share.
#[spectra_core::rt::test(paused)]
async fn counts_only_while_a_stop_waits() {
    let bus = Bus::new();
    let calls = Arc::new(AtomicU32::new(0));
    let c = calls.clone();
    let probe = move || {
        c.fetch_add(1, Ordering::SeqCst);
        async { Some(1) }
    };
    spectra_core::rt::spawn(run(bus.clone(), Config::default()));
    spectra_core::rt::spawn(watch_with(bus.clone(), probe));
    sleep(ms(10)).await;
    assert_eq!(calls.load(Ordering::SeqCst), 1, "the first count");
    win(&bus, true);
    sleep(ms(10_000)).await;
    assert_eq!(calls.load(Ordering::SeqCst), 1, "nothing while frames come");
    win(&bus, false);
    sleep(ms(3500)).await;
    let waiting = calls.load(Ordering::SeqCst);
    assert!(
        (4..=5).contains(&waiting),
        "counted after the stop: {waiting}"
    );
    win(&bus, true);
    sleep(ms(10_000)).await;
    assert_eq!(
        calls.load(Ordering::SeqCst),
        waiting,
        "stopped with the start"
    );
}

/// A stop with no stream left (a lone stop, or the share's stream already
/// gone) counts once: nothing is left to wait for, so no dump every second
/// (146: a daemon ran pw-dump every second for hours).
#[spectra_core::rt::test(paused)]
async fn no_stream_left_counts_once() {
    let bus = Bus::new();
    let calls = Arc::new(AtomicU32::new(0));
    let c = calls.clone();
    let probe = move || {
        c.fetch_add(1, Ordering::SeqCst);
        async { Some(0) }
    };
    spectra_core::rt::spawn(run(bus.clone(), Config::default()));
    spectra_core::rt::spawn(watch_with(bus.clone(), probe));
    sleep(ms(10)).await;
    win(&bus, false);
    sleep(ms(60_000)).await;
    assert_eq!(
        calls.load(Ordering::SeqCst),
        2,
        "the first count and one after the stop"
    );
}

/// Streams still there keep the count going until they go, then it stops.
#[spectra_core::rt::test(paused)]
async fn counts_until_the_streams_go() {
    let bus = Bus::new();
    let calls = Arc::new(AtomicU32::new(0));
    let left = Arc::new(AtomicU32::new(1));
    let (c, l) = (calls.clone(), left.clone());
    let probe = move || {
        c.fetch_add(1, Ordering::SeqCst);
        let n = l.load(Ordering::SeqCst);
        async move { Some(n) }
    };
    spectra_core::rt::spawn(watch_with(bus.clone(), probe));
    sleep(ms(10)).await;
    win(&bus, false);
    sleep(ms(5500)).await;
    let waiting = calls.load(Ordering::SeqCst);
    assert!(waiting >= 6, "counted while a stream was left: {waiting}");
    left.store(0, Ordering::SeqCst);
    sleep(ms(1000)).await;
    let gone = calls.load(Ordering::SeqCst);
    sleep(ms(60_000)).await;
    assert_eq!(
        calls.load(Ordering::SeqCst),
        gone,
        "stopped once none was left"
    );
}

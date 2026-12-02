use std::time::Duration;

use spectra::daemon::{self, Task};
use spectra::server::bind;
use spectra_core::bus::Bus;
use spectra_core::rt::io::AsyncWriteExt;

#[spectra_core::rt::test]
async fn failing_task_ends_daemon_and_removes_socket() {
    let dir = tempfile::tempdir().unwrap();
    let p = dir.path().join("s.sock");
    let l = bind(&p).unwrap();
    let bad: Task = Box::pin(async { Err(anyhow::anyhow!("boom")) });
    let r = daemon::run(&p, l, Bus::new(), vec![bad], std::future::pending()).await;
    assert_eq!(r.unwrap_err().to_string(), "boom");
    assert!(!p.exists());
}

#[spectra_core::rt::test]
async fn shutdown_removes_socket() {
    let dir = tempfile::tempdir().unwrap();
    let p = dir.path().join("s.sock");
    let l = bind(&p).unwrap();
    let idle: Task = Box::pin(std::future::pending());
    let shutdown = spectra_core::rt::time::sleep(Duration::from_millis(100));
    daemon::run(&p, l, Bus::new(), vec![idle], shutdown)
        .await
        .unwrap();
    assert!(!p.exists());
}

#[spectra_core::rt::test]
async fn protocol_mismatch_message() {
    let dir = tempfile::tempdir().unwrap();
    let p = dir.path().join("s.sock");
    let l = spectra_core::rt::net::UnixListener::bind(&p).unwrap();
    spectra_core::rt::spawn(async move {
        loop {
            let (mut s, _) = l.accept().await.unwrap();
            s.write_all(b"{\"type\":\"hello\",\"version\":2}\n")
                .await
                .unwrap();
            spectra_core::rt::time::sleep(Duration::from_secs(1)).await;
        }
    });
    let e = spectra::cli::status(&p).await.unwrap_err();
    assert_eq!(
        spectra::cli::format_error(&e),
        "spectra: protocol mismatch (daemon v2, cli v1)"
    );
    let e = spectra::cli::mode(&p, "gaming", "on").await.unwrap_err();
    assert_eq!(
        spectra::cli::format_error(&e),
        "spectra: protocol mismatch (daemon v2, cli v1)"
    );
}

/// A module holding a delete: the daemon asks it to flush before
/// stopping, and waits for it.
#[spectra_core::rt::test]
async fn shutdown_flushes_what_is_held() {
    use spectra_core::bus::Event;
    let dir = tempfile::tempdir().unwrap();
    let p = dir.path().join("s.sock");
    let l = bind(&p).unwrap();
    let bus = Bus::new();
    let flushed = std::sync::Arc::new(std::sync::atomic::AtomicBool::new(false));
    let f = flushed.clone();
    let b = bus.clone();
    let mut rx = bus.subscribe();
    let holder: Task = Box::pin(async move {
        spectra_core::rt::time::sleep(Duration::from_millis(20)).await;
        b.publish(Event::FlushHold(true));
        while let Ok(e) = rx.recv().await {
            if matches!(e, Event::Flush) {
                spectra_core::rt::time::sleep(Duration::from_millis(200)).await;
                f.store(true, std::sync::atomic::Ordering::SeqCst);
                b.publish(Event::FlushHold(false));
            }
        }
        Ok(())
    });
    let shutdown = spectra_core::rt::time::sleep(Duration::from_millis(100));
    daemon::run(&p, l, bus, vec![holder], shutdown)
        .await
        .unwrap();
    assert!(flushed.load(std::sync::atomic::Ordering::SeqCst));
}

/// Nothing held: no Flush, no wait.
#[spectra_core::rt::test]
async fn shutdown_without_holds_does_not_wait() {
    let dir = tempfile::tempdir().unwrap();
    let p = dir.path().join("s.sock");
    let l = bind(&p).unwrap();
    let idle: Task = Box::pin(std::future::pending());
    let t = std::time::Instant::now();
    daemon::run(
        &p,
        l,
        Bus::new(),
        vec![idle],
        spectra_core::rt::time::sleep(Duration::from_millis(50)),
    )
    .await
    .unwrap();
    assert!(t.elapsed() < Duration::from_secs(1));
}

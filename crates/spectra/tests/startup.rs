//! Fast start: the first state waits for the wallpaper and the bar (or
//! the gate's deadline), so a client never shows an empty desktop between a
//! cached state and the live one.

use std::time::{Duration, Instant};

use spectra::server::{bind, serve_gated};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::{BarInfo, Fit, WallpaperMap, WallpaperView};
use spectra_core::rt::io::{AsyncBufReadExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::time::timeout;

type Reader = spectra_core::rt::io::Lines<BufReader<UnixStream>>;

async fn start(gate: Duration) -> (tempfile::TempDir, std::path::PathBuf, Bus) {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("s.sock");
    let bus = Bus::new();
    let l = bind(&path).unwrap();
    spectra_core::rt::spawn(serve_gated(l, bus.clone(), spectra::server::SETTLE, gate));
    bus.publish(Event::Defaults(Vec::new()));
    (dir, path, bus)
}

async fn connect(path: &std::path::Path) -> Reader {
    BufReader::new(UnixStream::connect(path).await.unwrap()).lines()
}

async fn next(r: &mut Reader, within: Duration) -> Option<serde_json::Value> {
    let l = timeout(within, r.next_line()).await.ok()?.unwrap()?;
    Some(serde_json::from_str(&l).unwrap())
}

fn wallpaper() -> Event {
    let mut m = WallpaperMap::new();
    m.insert(
        "DP-1".into(),
        WallpaperView {
            path: Some("/w/a.jpg".into()),
            fit: Fit::default(),
        },
    );
    Event::slice(m)
}

#[spectra_core::rt::test]
async fn first_state_waits_for_wallpaper_and_bar() {
    let (_d, p, bus) = start(Duration::from_secs(10)).await;
    let mut r = connect(&p).await;
    let hello = next(&mut r, Duration::from_secs(2)).await.unwrap();
    assert_eq!(hello["type"], "hello", "hello at once");
    assert!(
        next(&mut r, Duration::from_millis(200)).await.is_none(),
        "no state before the wallpaper and the bar"
    );
    bus.publish(Event::slice(BarInfo::default()));
    assert!(
        next(&mut r, Duration::from_millis(200)).await.is_none(),
        "the bar alone is not enough"
    );
    bus.publish(wallpaper());
    let s = next(&mut r, Duration::from_secs(2)).await.unwrap();
    assert_eq!(s["type"], "state");
    assert_eq!(s["wallpaper"]["DP-1"]["path"], "/w/a.jpg");
}

#[spectra_core::rt::test]
async fn first_state_comes_at_the_deadline_anyway() {
    let (_d, p, _bus) = start(Duration::from_millis(300)).await;
    let t = Instant::now();
    let mut r = connect(&p).await;
    next(&mut r, Duration::from_secs(2)).await.unwrap();
    let s = next(&mut r, Duration::from_secs(2)).await.unwrap();
    assert_eq!(s["type"], "state");
    assert!(
        t.elapsed() >= Duration::from_millis(250),
        "{:?}",
        t.elapsed()
    );
}

#[spectra_core::rt::test]
async fn later_clients_get_the_state_at_once() {
    let (_d, p, bus) = start(Duration::from_secs(10)).await;
    bus.publish(Event::slice(BarInfo::default()));
    bus.publish(wallpaper());
    spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
    let mut r = connect(&p).await;
    next(&mut r, Duration::from_secs(2)).await.unwrap();
    let s = next(&mut r, Duration::from_millis(500)).await.unwrap();
    assert_eq!(s["wallpaper"]["DP-1"]["path"], "/w/a.jpg");
}

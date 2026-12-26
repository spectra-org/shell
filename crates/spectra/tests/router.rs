//! Protocol v2 (196) on the daemon socket, beside v1.

use std::time::Duration;

use spectra::server::{SETTLE, bind, serve_with};
use spectra_core::bus::{Bus, Event};
use spectra_core::model::Mode;
use spectra_core::rt::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, NextLine};
use spectra_core::rt::net::UnixStream;
use spectra_core::rt::time::timeout;

type Reader = spectra_core::rt::io::Lines<BufReader<UnixStream>>;

async fn start() -> (tempfile::TempDir, std::path::PathBuf, Bus) {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("s.sock");
    let bus = Bus::new();
    let l = bind(&path).unwrap();
    spectra_core::rt::spawn(serve_with(l, bus.clone(), SETTLE));
    (dir, path, bus)
}

async fn connect(path: &std::path::Path) -> (Reader, UnixStream) {
    let s = UnixStream::connect(path).await.unwrap();
    (BufReader::new(s.clone()).lines(), s)
}

async fn next_of(r: &mut Reader, kind: &str) -> serde_json::Value {
    loop {
        let l = timeout(Duration::from_secs(2), r.next_line())
            .await
            .expect("timeout")
            .unwrap()
            .expect("eof");
        let v: serde_json::Value = serde_json::from_str(&l).unwrap();
        if v["type"] == kind {
            return v;
        }
    }
}

#[spectra_core::rt::test]
async fn graph_and_subscribe_answer_on_the_v1_socket() {
    let (_d, p, _bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next_of(&mut r, "state").await;
    w.write_all(b"{\"type\":\"graph\"}\n{\"type\":\"subscribe\",\"contract\":\"config@1\"}\n")
        .await
        .unwrap();
    let g = next_of(&mut r, "graph").await;
    assert!(
        g["graph"]["contracts"]
            .as_array()
            .unwrap()
            .iter()
            .any(|c| c["id"] == "config@1")
    );
    let s = next_of(&mut r, "snapshot").await;
    assert_eq!(s["contract"], "config@1");
    w.write_all(b"{\"type\":\"subscribe\",\"contract\":\"nope\"}\n")
        .await
        .unwrap();
    assert!(
        next_of(&mut r, "error").await["message"]
            .as_str()
            .unwrap()
            .contains("bad message")
    );
}

#[spectra_core::rt::test]
async fn a_router_client_gets_no_more_v1_state() {
    let (_d, p, bus) = start().await;
    let (mut r, mut w) = connect(&p).await;
    next_of(&mut r, "state").await;
    w.write_all(b"{\"type\":\"router\"}\n{\"type\":\"graph\"}\n")
        .await
        .unwrap();
    next_of(&mut r, "graph").await;
    bus.publish(Event::ModesChanged(vec![Mode::Gaming]));
    w.write_all(b"{\"type\":\"graph\"}\n").await.unwrap();
    // The next line is the graph, not the gaming state.
    let l = timeout(Duration::from_secs(2), r.next_line())
        .await
        .unwrap()
        .unwrap()
        .unwrap();
    assert!(l.starts_with("{\"type\":\"graph\""), "{l}");
}

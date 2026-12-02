//! Adapter: counts xdg-desktop-portal-hyprland's screencast streams in
//! `pw-dump` (read-only: one dump, then it exits).
//!
//! xdph 1.5.0 (`src/portals/Screencopy.cpp`) makes one PipeWire stream per
//! screencast: `pw_stream_new(core, "xdph-streaming-<random>", {media.class
//! = Video/Source})`. Depending on the PipeWire version that name ends up in
//! `node.name` or `media.name`, and `node.name` may be the app's name; the
//! client is xdph itself (on NixOS its binary is
//! `.xdg-desktop-portal-hyprland-wrapped`). A stream counts when it is a
//! `Video/Source` node and any of those say xdph. Webcams (v4l2, libcamera)
//! are `Video/Source` too and never count. Only these props are read; no
//! window titles are in them.

use std::collections::HashMap;
use std::fs::{File, OpenOptions};
use std::io::{Read, Seek, SeekFrom};
use std::os::unix::fs::OpenOptionsExt;
use std::path::PathBuf;
use std::sync::atomic::{AtomicU32, Ordering};

use serde::Deserialize;
use serde_json::Value;

#[derive(Deserialize)]
struct Object {
    #[serde(default)]
    id: u64,
    #[serde(rename = "type", default)]
    kind: String,
    #[serde(default)]
    info: Option<Info>,
}

#[derive(Deserialize)]
struct Info {
    #[serde(default)]
    props: HashMap<String, Value>,
}

const XDPH: &str = "xdg-desktop-portal-hyprland";
const STREAM: &str = "xdph-streaming";

fn text<'a>(props: &'a HashMap<String, Value>, key: &str) -> &'a str {
    props.get(key).and_then(Value::as_str).unwrap_or("")
}

fn is_xdph_app(props: &HashMap<String, Value>) -> bool {
    [
        "application.name",
        "application.process.binary",
        "node.name",
    ]
    .iter()
    .any(|k| text(props, k).contains(XDPH))
}

/// xdph's running screencast streams in a `pw-dump` reply; `None` when it
/// isn't one.
pub fn count(dump: &str) -> Option<u32> {
    let objects: Vec<Object> = serde_json::from_str(dump).ok()?;
    let xdph_clients: Vec<u64> = objects
        .iter()
        .filter(|o| o.kind == "PipeWire:Interface:Client")
        .filter(|o| o.info.as_ref().is_some_and(|i| is_xdph_app(&i.props)))
        .map(|o| o.id)
        .collect();
    let n = objects
        .iter()
        .filter(|o| o.kind == "PipeWire:Interface:Node")
        .filter_map(|o| o.info.as_ref())
        .filter(|i| text(&i.props, "media.class") == "Video/Source")
        .filter(|i| {
            let p = &i.props;
            text(p, "node.name").starts_with(STREAM)
                || text(p, "media.name").starts_with(STREAM)
                || is_xdph_app(p)
                || p.get("client.id")
                    .and_then(Value::as_u64)
                    .is_some_and(|c| xdph_clients.contains(&c))
        })
        .count();
    u32::try_from(n).ok()
}

/// One `pw-dump` (2 s at most); `None` when it can't run or answers nothing
/// usable. Its output goes to an unlinked file read once it exits: pw-dump
/// writes a few hundred KB in ~30-byte pieces, and reading them from a pipe
/// woke the daemon for each (146).
pub async fn probe() -> Option<u32> {
    probe_with("pw-dump".as_ref()).await
}

async fn probe_with(program: &std::ffi::OsStr) -> Option<u32> {
    spectra_core::rt::wakes::count("child pw-dump");
    let mut file = scratch_file().ok()?;
    let run = spectra_core::rt::process::Command::new(program)
        .stdin(std::process::Stdio::null())
        .stdout(file.try_clone().ok()?)
        .stderr(std::process::Stdio::null())
        .kill_on_drop(true)
        .status();
    let status = spectra_core::rt::time::timeout(std::time::Duration::from_secs(2), run)
        .await
        .ok()?
        .ok()?;
    if !status.success() {
        return None;
    }
    let mut dump = String::new();
    file.seek(SeekFrom::Start(0)).ok()?;
    file.read_to_string(&mut dump).ok()?;
    count(&dump)
}

/// A new file in the runtime dir (else the temp dir), already unlinked.
fn scratch_file() -> std::io::Result<File> {
    static N: AtomicU32 = AtomicU32::new(0);
    let dir = std::env::var_os("XDG_RUNTIME_DIR")
        .map(PathBuf::from)
        .filter(|d| d.is_dir())
        .unwrap_or_else(std::env::temp_dir);
    let path = dir.join(format!(
        ".spectra-pw-dump-{}-{}",
        std::process::id(),
        N.fetch_add(1, Ordering::Relaxed)
    ));
    let file = OpenOptions::new()
        .read(true)
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(&path)?;
    std::fs::remove_file(&path)?;
    Ok(file)
}

#[cfg(test)]
mod tests {
    use super::*;

    // Shaped like `pw-dump` while sharing: a webcam (Video/Source too), xdph's
    // client and its stream in the shapes PipeWire may give it, an audio
    // node. Trimmed to the props this reads.
    const DUMP: &str = include_str!("../../tests/fixtures/pw-dump-sharing.json");

    #[test]
    fn counts_xdph_streams_not_webcams() {
        assert_eq!(count(DUMP), Some(3));
    }

    #[test]
    fn idle_system_has_none() {
        let idle = r#"[{"id":73,"type":"PipeWire:Interface:Node","info":{"props":{"media.class":"Video/Source","node.name":"v4l2_input.pci-0000_49_00.4-usb-0_2.4.1_1.0","client.id":35}}}]"#;
        assert_eq!(count(idle), Some(0));
    }

    /// A stand-in that writes the fixture in 28-byte pieces, like pw-dump.
    #[spectra_core::rt::test]
    async fn probe_reads_a_dump_written_in_small_pieces() {
        let d = std::env::temp_dir().join(format!("spectra-pw-dump-test-{}", std::process::id()));
        std::fs::create_dir_all(&d).unwrap();
        let fixture = d.join("dump.json");
        std::fs::write(&fixture, DUMP).unwrap();
        let fake = d.join("pw-dump");
        let script = format!(
            "#!/bin/sh\nexec dd if={} bs=28 status=none\n",
            fixture.display()
        );
        std::fs::write(&fake, script).unwrap();
        std::fs::set_permissions(&fake, std::os::unix::fs::PermissionsExt::from_mode(0o755))
            .unwrap();
        let got = probe_with(fake.as_os_str()).await;
        let failing = probe_with(d.join("missing").as_os_str()).await;
        std::fs::remove_dir_all(&d).unwrap();
        assert_eq!(got, Some(3));
        assert_eq!(failing, None);
    }

    #[test]
    fn not_a_dump() {
        assert_eq!(count("pw-dump: can't connect"), None);
        assert_eq!(count("[]"), Some(0));
    }
}

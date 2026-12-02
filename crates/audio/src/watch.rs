//! Follows `pw-dump --monitor` (read-only; event-driven, no polling) and
//! publishes `Event::AudioCapture` whenever the recording apps change.

use std::io::Read;
use std::process::{Child, Command, Stdio};

use serde_json::Value;
use spectra_core::bus::{Bus, Event};
use spectra_core::rt::sync::mpsc;

use crate::capture::Streams;

/// Kills our own `pw-dump` when the task goes (a config reload).
struct Own(Child);

impl Drop for Own {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

/// Runs `pw-dump --monitor`; without it, logs once and does nothing.
pub async fn run(bus: Bus) -> anyhow::Result<()> {
    let child = Command::new("pw-dump")
        .arg("--monitor")
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn();
    let mut child = match child {
        Ok(c) => Own(c),
        Err(e) => {
            eprintln!("audio: no pw-dump ({e}); audio.capture never holds");
            return std::future::pending().await;
        }
    };
    let Some(out) = child.0.stdout.take() else {
        return std::future::pending().await;
    };
    let r = follow(bus, out).await;
    drop(child);
    r
}

/// The watcher over any stream of `pw-dump` arrays (the port; tests feed a
/// fake one). Returns when the stream ends.
pub async fn follow(bus: Bus, reader: impl Read + Send + 'static) -> anyhow::Result<()> {
    let (tx, mut rx) = mpsc::unbounded_channel::<Value>();
    std::thread::spawn(move || {
        // Buffered: serde_json reads a bare reader one byte per syscall.
        let reader = std::io::BufReader::with_capacity(64 * 1024, reader);
        let values = serde_json::Deserializer::from_reader(reader).into_iter::<Value>();
        for v in values {
            let Ok(v) = v else { break };
            if tx.send(v).is_err() {
                break;
            }
        }
    });
    let mut streams = Streams::default();
    let mut last: Vec<String> = Vec::new();
    while let Some(v) = rx.recv().await {
        streams.apply(&v);
        let apps = streams.apps();
        if apps != last {
            let started = apps.iter().filter(|a| !last.contains(a)).cloned().collect();
            bus.publish(Event::AudioCapture {
                apps: apps.clone(),
                started,
            });
            last = apps;
        }
    }
    eprintln!("audio: pw-dump ended; audio.capture no longer follows");
    std::future::pending().await
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Duration;

    #[spectra_core::rt::test]
    async fn a_fake_pw_dump_stream_publishes_the_recording_apps() {
        let stream = concat!(
            r#"[{"id": 40, "type": "PipeWire:Interface:Node", "info": {"props": {"media.class": "Stream/Input/Audio", "application.name": "vesktop"}}}]"#,
            "\n",
            r#"[{"id": 41, "type": "PipeWire:Interface:Node", "info": {"props": {"media.class": "Stream/Output/Audio", "application.name": "mpv"}}}]"#,
            "\n",
            r#"[{"id": 40, "info": null}]"#,
            "\n",
        );
        let bus = Bus::new();
        let mut rx = bus.subscribe();
        spectra_core::rt::spawn(follow(bus.clone(), std::io::Cursor::new(stream)));
        let mut seen = Vec::new();
        while let Ok(Ok(e)) =
            spectra_core::rt::time::timeout(Duration::from_millis(300), rx.recv()).await
        {
            if let Event::AudioCapture { apps, started } = e {
                seen.push((apps, started));
            }
        }
        let vesktop = vec!["vesktop".to_string()];
        assert_eq!(seen, [(vesktop.clone(), vesktop), (vec![], vec![])]);
    }
}

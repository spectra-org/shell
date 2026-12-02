//! `spectra record` and `spectra lock`.

use std::path::Path;
use std::time::Duration;

use super::send;

/// Starts or stops a recording, or with `pause` pauses or resumes it.
pub async fn record(
    path: &Path,
    region: bool,
    sound: bool,
    clipboard: bool,
    pause: bool,
) -> anyhow::Result<()> {
    if pause {
        return send(path, serde_json::json!({"type":"record_pause"})).await;
    }
    send(path, record_msg(region, sound, clipboard)).await
}

fn record_msg(region: bool, sound: bool, clipboard: bool) -> serde_json::Value {
    serde_json::json!({"type":"record","region":region,"sound":sound,"clipboard":clipboard})
}

/// Requests a lock. With `wait`, retries every 500 ms for up to 60 s while the daemon is down.
pub async fn lock(path: &Path, wait: bool) -> anyhow::Result<()> {
    let msg = serde_json::json!({"type":"lock"});
    if !wait {
        return send(path, msg).await;
    }
    let deadline = spectra_core::rt::time::Instant::now() + Duration::from_secs(60);
    loop {
        match send(path, msg.clone()).await {
            Err(e)
                if e.to_string() == "spectra daemon not running"
                    && spectra_core::rt::time::Instant::now() < deadline =>
            {
                spectra_core::rt::time::sleep(Duration::from_millis(500)).await;
            }
            r => return r,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn record_msg_shape() {
        assert_eq!(
            record_msg(true, false, true),
            serde_json::json!({"type":"record","region":true,"sound":false,"clipboard":true})
        );
        assert_eq!(
            record_msg(false, false, false),
            serde_json::json!({"type":"record","region":false,"sound":false,"clipboard":false})
        );
    }
}

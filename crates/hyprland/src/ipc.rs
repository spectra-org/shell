//! Hyprland socket access.

use std::path::PathBuf;

use anyhow::{Context, Result, bail};
use spectra_core::rt::io::{AsyncReadExt, AsyncWriteExt};
use spectra_core::rt::net::UnixStream;

pub fn socket_dir() -> Result<PathBuf> {
    let Ok(sig) = std::env::var("HYPRLAND_INSTANCE_SIGNATURE") else {
        bail!("not running under Hyprland: HYPRLAND_INSTANCE_SIGNATURE is unset");
    };
    let runtime = std::env::var("XDG_RUNTIME_DIR").context("XDG_RUNTIME_DIR is unset")?;
    Ok(PathBuf::from(runtime).join("hypr").join(sig))
}

/// Send one command on the request socket and read the reply to EOF.
pub async fn request(cmd: &str) -> Result<String> {
    request_at(&socket_dir()?, cmd).await
}

pub(crate) async fn request_at(dir: &std::path::Path, cmd: &str) -> Result<String> {
    let path = dir.join(".socket.sock");
    let mut s = UnixStream::connect(&path)
        .await
        .with_context(|| format!("connecting to {}", path.display()))?;
    s.write_all(cmd.as_bytes()).await?;
    let mut out = Vec::new();
    s.read_to_end(&mut out).await?;
    Ok(String::from_utf8_lossy(&out).into_owned())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::Mutex;

    static ENV: Mutex<()> = Mutex::new(());

    #[test]
    fn missing_signature_errors() {
        let _g = ENV.lock().unwrap_or_else(|e| e.into_inner());
        // SAFETY: env mutation is serialized by ENV; no other test touches it.
        unsafe { std::env::remove_var("HYPRLAND_INSTANCE_SIGNATURE") };
        let err = socket_dir().unwrap_err();
        assert_eq!(
            err.to_string(),
            "not running under Hyprland: HYPRLAND_INSTANCE_SIGNATURE is unset"
        );
    }

    /// Live smoke test; needs a running Hyprland.
    #[spectra_core::rt::test]
    #[ignore]
    #[allow(clippy::await_holding_lock)] // serializes env access only
    async fn live_snapshot() {
        let _g = ENV.lock().unwrap_or_else(|e| e.into_inner());
        let m = request("j/monitors").await.unwrap();
        let c = request("j/clients").await.unwrap();
        let s = crate::parse::snapshot(&m, &c).unwrap();
        assert!(!s.monitors.is_empty());
    }

    /// Live smoke test; needs a running Hyprland.
    #[spectra_core::rt::test]
    #[ignore]
    #[allow(clippy::await_holding_lock)] // serializes env access only
    async fn live_capture_monitors() {
        let _g = ENV.lock().unwrap_or_else(|e| e.into_inner());
        assert!(!crate::capture_monitors().await.unwrap().is_empty());
    }
}

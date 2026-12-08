//! Whether the focused monitor shows a fullscreen window, asked at the
//! moment it matters (the SUPER tap) rather than tracked: a tracked flag
//! goes stale when a fullscreen window closes without leaving fullscreen.

use anyhow::{Context, Result};
use serde::Deserialize;

#[derive(Deserialize)]
struct Active {
    #[serde(default, rename = "hasfullscreen")]
    has_fullscreen: bool,
}

/// From `j/activeworkspace` (the focused monitor's workspace).
pub fn from_active_workspace(json: &str) -> Result<bool> {
    let a: Active = serde_json::from_str(json).context("parsing j/activeworkspace")?;
    Ok(a.has_fullscreen)
}

/// Asks Hyprland now.
pub async fn focused() -> Result<bool> {
    from_active_workspace(&crate::ipc::request("j/activeworkspace").await?)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_flag() {
        let on = r#"{"id":3,"name":"3","monitor":"DP-1","windows":2,"hasfullscreen":true,"lastwindow":"0x1"}"#;
        let off = r#"{"id":3,"name":"3","monitor":"DP-1","windows":0,"hasfullscreen":false}"#;
        assert!(from_active_workspace(on).unwrap());
        assert!(!from_active_workspace(off).unwrap());
    }

    #[test]
    fn missing_flag_is_not_fullscreen_and_junk_is_an_error() {
        assert!(!from_active_workspace(r#"{"id":1}"#).unwrap());
        assert!(from_active_workspace("unknown request").is_err());
    }
}

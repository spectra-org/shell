//! Which monitor the picker opens on: the one Hyprland says has the focus
//! when xdph starts it (the screen the user clicked "share" on), asked once
//! over Hyprland's socket. Quickshell's own `focusedMonitor` is unset in a
//! fresh process until Hyprland sends an event, so it opened on the first
//! screen instead.

use std::io::{Read, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::time::Duration;

/// The focused monitor's name from `j/monitors`.
pub fn focused_in(json: &str) -> Option<String> {
    let all: Vec<serde_json::Value> = serde_json::from_str(json).ok()?;
    all.iter()
        .find(|m| m.get("focused").and_then(|f| f.as_bool()) == Some(true))
        .and_then(|m| m.get("name")?.as_str())
        .filter(|n| !n.is_empty())
        .map(str::to_string)
}

/// Hyprland's request socket from the environment xdph passes.
fn socket() -> Option<PathBuf> {
    let sig = std::env::var_os("HYPRLAND_INSTANCE_SIGNATURE").filter(|s| !s.is_empty())?;
    let rt = std::env::var_os("XDG_RUNTIME_DIR").filter(|s| !s.is_empty())?;
    Some(
        PathBuf::from(rt)
            .join("hypr")
            .join(sig)
            .join(".socket.sock"),
    )
}

/// Asks Hyprland (half a second at most); `None` when it can't tell.
pub fn focused() -> Option<String> {
    let mut s = UnixStream::connect(socket()?).ok()?;
    let limit = Some(Duration::from_millis(500));
    s.set_read_timeout(limit).ok()?;
    s.set_write_timeout(limit).ok()?;
    s.write_all(b"j/monitors").ok()?;
    let mut out = String::new();
    s.take(1 << 20).read_to_string(&mut out).ok()?;
    focused_in(&out)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_the_focused_one() {
        let json = r#"[{"name":"DP-1","focused":false},{"name":"DP-3","focused":true}]"#;
        assert_eq!(focused_in(json).as_deref(), Some("DP-3"));
        assert_eq!(focused_in(r#"[{"name":"DP-1","focused":false}]"#), None);
        assert_eq!(focused_in("not json"), None);
        assert_eq!(focused_in("[]"), None);
    }
}

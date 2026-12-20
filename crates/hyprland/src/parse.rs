//! Pure JSON -> Snapshot conversion. No IO.

use std::collections::HashMap;

use anyhow::{Context, Result};
use serde::Deserialize;
use spectra_core::model::{CaptureMonitor, Monitor, Snapshot, Window};

/// A workspace reference. Hyprland 0.57.1 gives special workspaces no `id`
/// (null or left out), in clients and monitors alike, so those get one made
/// from the name (`ws_id`). An empty name and no id (or id 0) is "none".
#[derive(Deserialize, Default)]
struct WsRef {
    #[serde(default)]
    id: Option<i64>,
    #[serde(default)]
    name: String,
}

impl WsRef {
    fn get(&self) -> Option<i64> {
        match self.id {
            Some(0) | None if self.name.is_empty() => None,
            Some(id) => Some(id),
            None => Some(ws_id(&self.name)),
        }
    }
}

/// A stable negative id for a workspace Hyprland gives none: below Hyprland's
/// own special ids (-99 and up), from an FNV-1a hash of the name.
fn ws_id(name: &str) -> i64 {
    let hash = name.bytes().fold(0xcbf2_9ce4_8422_2325_u64, |h, b| {
        (h ^ u64::from(b)).wrapping_mul(0x0100_0000_01b3)
    });
    -1000 - i64::try_from(hash % 1_000_000_000).unwrap_or(0)
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct RawMonitor {
    id: i64,
    name: String,
    #[serde(default)]
    description: String,
    #[serde(default)]
    make: String,
    #[serde(default)]
    model: String,
    #[serde(default)]
    serial: String,
    x: i32,
    width: i32,
    height: i32,
    active_workspace: WsRef,
    #[serde(default)]
    special_workspace: WsRef,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct RawClient {
    #[serde(default)]
    address: String,
    class: String,
    pid: i32,
    #[serde(default)]
    content_type: String,
    mapped: bool,
    hidden: bool,
    workspace: WsRef,
    monitor: i64,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct RawCaptureMonitor {
    name: String,
    x: i32,
    y: i32,
    width: i32,
    height: i32,
    scale: f64,
    refresh_rate: f64,
    #[serde(default)]
    focused: bool,
}

/// Parses the `j/monitors` reply into what capture needs.
pub fn capture_monitors_from(monitors_json: &str) -> Result<Vec<CaptureMonitor>> {
    let raw: Vec<RawCaptureMonitor> =
        serde_json::from_str(monitors_json).context("parsing j/monitors")?;
    Ok(raw
        .into_iter()
        .map(|m| CaptureMonitor {
            name: m.name,
            x: m.x,
            y: m.y,
            width: m.width,
            height: m.height,
            scale: m.scale,
            refresh_hz: m.refresh_rate,
            focused: m.focused,
        })
        .collect())
}

pub fn snapshot(monitors_json: &str, clients_json: &str) -> Result<Snapshot> {
    let raw_monitors: Vec<RawMonitor> =
        serde_json::from_str(monitors_json).context("parsing j/monitors")?;
    let raw_clients: Vec<RawClient> =
        serde_json::from_str(clients_json).context("parsing j/clients")?;

    let names: HashMap<i64, &str> = raw_monitors
        .iter()
        .map(|m| (m.id, m.name.as_str()))
        .collect();

    let windows = raw_clients
        .iter()
        .filter(|c| c.mapped)
        .map(|c| Window {
            address: c.address.clone(),
            class: c.class.clone(),
            pid: c.pid,
            content_type: c.content_type.clone(),
            workspace: c.workspace.get().unwrap_or_default(),
            monitor: names
                .get(&c.monitor)
                .copied()
                .unwrap_or_default()
                .to_string(),
            hidden: c.hidden,
        })
        .collect();

    let monitors = raw_monitors
        .iter()
        .map(|m| Monitor {
            name: m.name.clone(),
            x: m.x,
            width: m.width,
            height: m.height,
            active_ws: m.active_workspace.get().unwrap_or_default(),
            special_ws: m.special_workspace.get(),
            description: m.description.clone(),
            make: m.make.clone(),
            model: m.model.clone(),
            serial: m.serial.clone(),
        })
        .collect();

    Ok(Snapshot { monitors, windows })
}

#[cfg(test)]
mod tests {
    use super::*;

    const MON: &str = include_str!("../tests/fixtures/monitors.json");
    const CLI: &str = include_str!("../tests/fixtures/clients.json");

    #[test]
    fn parses_three_monitors() {
        let s = snapshot(MON, CLI).unwrap();
        let names: Vec<_> = s.monitors.iter().map(|m| m.name.as_str()).collect();
        assert_eq!(names, ["DP-2", "DP-1", "DP-3"]);
        let by = |n: &str| s.monitors.iter().find(|m| m.name == n).unwrap();
        assert_eq!(by("DP-1").special_ws, Some(-98));
        assert_eq!(by("DP-2").special_ws, None);
    }

    #[test]
    fn parses_description() {
        let s = snapshot(MON, CLI).unwrap();
        let by = |n: &str| s.monitors.iter().find(|m| m.name == n).unwrap();
        assert_eq!(by("DP-1").description, "AOC U34G2G4R3 0x0001");
        assert_eq!(by("DP-2").description, "AOC CQ27G4 0x0002");
        assert_eq!(by("DP-3").description, "AOC CQ27G4 0x0003");
        assert_eq!(by("DP-3").make, "AOC");
        assert_eq!(by("DP-3").model, "CQ27G4");
        assert_eq!(by("DP-3").serial, "0x0003");
    }

    #[test]
    fn missing_description_is_empty() {
        let mon = r#"[{"id":0,"name":"DP-1","x":0,"y":0,"width":1,"height":1,"activeWorkspace":{"id":1,"name":"1"},"specialWorkspace":{"id":0,"name":""}}]"#;
        let s = snapshot(mon, "[]").unwrap();
        assert_eq!(s.monitors[0].description, "");
    }

    #[test]
    fn special_workspace_without_id_is_none() {
        // Hyprland 0.57.1 shape: no `id` when no special workspace is open.
        let mon = r#"[{"id":0,"name":"DP-1","x":0,"y":0,"width":1,"height":1,"activeWorkspace":{"address":"1","id":1,"type":"normal","name":"1"},"specialWorkspace":{"address":"","type":"","name":""}}]"#;
        let s = snapshot(mon, "[]").unwrap();
        assert_eq!(s.monitors[0].special_ws, None);
    }

    #[test]
    fn special_workspace_ids_from_names() {
        // Hyprland 0.57.1: special workspaces have no `id` (null or left out),
        // in clients and in monitors, even while open.
        let mon = r#"[{"id":0,"name":"DP-1","x":0,"y":0,"width":1,"height":1,"activeWorkspace":{"id":1,"name":"1"},"specialWorkspace":{"address":"special:magic","type":"special","name":"special:magic"}},{"id":1,"name":"DP-2","x":1,"y":0,"width":1,"height":1,"activeWorkspace":{"id":2,"name":"2"},"specialWorkspace":{"address":"","type":"","name":""}}]"#;
        let cli = r#"[{"class":"a","pid":1,"mapped":true,"hidden":false,"workspace":{"address":"special:magic","type":"special","name":"special:magic"},"monitor":0},{"class":"b","pid":2,"mapped":true,"hidden":false,"workspace":{"id":null,"name":"special:other"},"monitor":0}]"#;
        let s = snapshot(mon, cli).unwrap();
        let a = s.windows.iter().find(|w| w.class == "a").unwrap().workspace;
        let b = s.windows.iter().find(|w| w.class == "b").unwrap().workspace;
        assert!(a < 0 && b < 0 && a != b);
        assert_eq!(s.monitors[0].special_ws, Some(a));
        assert_eq!(s.monitors[1].special_ws, None);
    }

    #[test]
    fn maps_monitor_id_to_name() {
        let s = snapshot(MON, CLI).unwrap();
        let w = s.windows.iter().find(|w| w.class == "vesktop").unwrap();
        assert_eq!(w.monitor, "DP-3");
    }

    #[test]
    fn drops_unmapped_clients() {
        assert_eq!(snapshot(MON, CLI).unwrap().windows.len(), 3);
    }

    const CAP: &str = r#"[
      {"id":0,"name":"DP-1","description":"x","x":0,"y":0,"width":3840,"height":2160,"refreshRate":143.912,"scale":2.0,"focused":false,"activeWorkspace":{"id":1,"name":"1"}},
      {"id":1,"name":"DP-2","x":1920,"y":-200,"width":2560,"height":1440,"refreshRate":59.951,"scale":1.0,"focused":true}
    ]"#;

    #[test]
    fn capture_monitors_parse() {
        let m = capture_monitors_from(CAP).unwrap();
        assert_eq!(m.len(), 2);
        assert_eq!(m[0].name, "DP-1");
        assert_eq!((m[0].width, m[0].height, m[0].scale), (3840, 2160, 2.0));
        assert!((m[0].refresh_hz - 143.912).abs() < 1e-9);
        assert!(!m[0].focused);
        assert_eq!((m[1].x, m[1].y), (1920, -200));
        assert!(m[1].focused);
        assert!(capture_monitors_from("nope").is_err());
    }

    #[test]
    fn touches_uses_logical_size() {
        let m = capture_monitors_from(CAP).unwrap();
        // DP-1 is 3840 wide at scale 2: logical 1920, so x = 2000 is outside it.
        assert!(!m[0].touches(2000, 0, 10, 10));
        assert!(m[0].touches(1900, 0, 10, 10));
        assert!(!m[0].touches(1920, 0, 10, 10));
        assert!(m[1].touches(1900, -100, 100, 10));
    }
}

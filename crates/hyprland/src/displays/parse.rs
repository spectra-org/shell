//! `j/monitors all` -> the display model. Pure.

use anyhow::Result;
use serde::Deserialize;
use spectra_core::model::{Output, OutputSetting, VideoMode, Vrr};

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Raw {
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
    width: i32,
    height: i32,
    #[serde(default)]
    refresh_rate: f64,
    x: i32,
    y: i32,
    #[serde(default = "one")]
    scale: f64,
    #[serde(default)]
    transform: u8,
    #[serde(default)]
    disabled: bool,
    #[serde(default)]
    vrr: bool,
    /// Another monitor's id, or "none".
    #[serde(default)]
    mirror_of: String,
    #[serde(default)]
    current_format: String,
    #[serde(default)]
    available_modes: Vec<String>,
}

fn one() -> f64 {
    1.0
}

/// `"2560x1440@179.95Hz"`.
fn mode(s: &str) -> Option<VideoMode> {
    let (size, hz) = s.split_once('@')?;
    let (w, h) = size.split_once('x')?;
    Some(VideoMode {
        width: w.parse().ok()?,
        height: h.parse().ok()?,
        refresh: hz.trim_end_matches("Hz").parse().ok()?,
    })
}

/// Every output Hyprland knows (`j/monitors all`). The VRR setting reads
/// back as on/off only (Hyprland reports whether it is active).
pub fn outputs(json: &str) -> Result<Vec<Output>> {
    let raw: Vec<Raw> = serde_json::from_str(json)?;
    let name_of = |id: &str| {
        let id: i64 = id.parse().ok()?;
        raw.iter().find(|r| r.id == id).map(|r| r.name.clone())
    };
    Ok(raw
        .iter()
        .map(|r| Output {
            description: r.description.clone(),
            make: r.make.clone(),
            model: r.model.clone(),
            serial: r.serial.clone(),
            modes: r.available_modes.iter().filter_map(|m| mode(m)).collect(),
            now: OutputSetting {
                output: r.name.clone(),
                enabled: !r.disabled,
                mode: VideoMode {
                    width: r.width,
                    height: r.height,
                    refresh: (r.refresh_rate * 1000.0).round() / 1000.0,
                },
                x: r.x,
                y: r.y,
                scale: r.scale,
                transform: r.transform % 4,
                mirror: name_of(&r.mirror_of),
                vrr: if r.vrr { Vrr::On } else { Vrr::Off },
                ten_bit: r.current_format.contains("2101010"),
            },
        })
        .collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_what_the_nested_hyprland_sent() {
        // Shapes from `hyprctl -j monitors all` on 0.57.2 (nested).
        let j = r#"[
 {"id":0,"name":"WAYLAND-1","description":"","make":"","model":"","serial":"","width":1280,"height":720,"refreshRate":60.00000,"x":1280,"y":0,"scale":1.25,"transform":0,"disabled":false,"vrr":false,"mirrorOf":"none","currentFormat":"XRGB8888","availableModes":["1920x1080@60.00Hz"]},
 {"id":1,"name":"PROBE-1","description":"Dell U2723QE X","width":1280,"height":720,"refreshRate":59.951,"x":1280,"y":0,"scale":1,"transform":1,"disabled":false,"vrr":true,"mirrorOf":"0","currentFormat":"XRGB2101010","availableModes":[]},
 {"id":2,"name":"eDP-1","width":1920,"height":1200,"refreshRate":60,"x":0,"y":0,"scale":1,"transform":0,"disabled":true,"mirrorOf":"none"}
]"#;
        let o = outputs(j).unwrap();
        assert_eq!(o[0].modes[0].refresh, 60.0);
        assert_eq!(o[0].now.scale, 1.25);
        assert_eq!(o[0].now.mirror, None);
        assert_eq!(o[1].now.mirror.as_deref(), Some("WAYLAND-1"));
        assert!(o[1].now.ten_bit && o[1].now.vrr == Vrr::On);
        assert_eq!(o[1].now.transform, 1);
        assert_eq!(o[1].now.mode.refresh, 59.951);
        assert!(!o[2].now.enabled);
        assert_eq!(o[2].name(), "eDP-1");
    }
}

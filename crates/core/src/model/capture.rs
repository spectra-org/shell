use serde::{Deserialize, Serialize};

/// Screenshot availability, sent to the shell. `temp_dir` is where the
/// shell writes picks; the daemon only accepts plain `*.png` names from it.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct CaptureInfo {
    pub screenshot: bool,
    pub temp_dir: Option<String>,
}

/// A monitor as capture needs it, from a fresh Hyprland query.
/// `x`, `y` are logical layout coordinates; `width`, `height` are pixels.
#[derive(Clone, Debug, PartialEq)]
pub struct CaptureMonitor {
    pub name: String,
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
    pub scale: f64,
    pub refresh_hz: f64,
    pub focused: bool,
}

impl CaptureMonitor {
    /// Whether the rectangle (logical coordinates) overlaps this monitor's
    /// logical area (`width / scale` by `height / scale`).
    pub fn touches(&self, x: i32, y: i32, w: i32, h: i32) -> bool {
        let lw = (f64::from(self.width) / self.scale).round() as i32;
        let lh = (f64::from(self.height) / self.scale).round() as i32;
        x < self.x + lw && x + w > self.x && y < self.y + lh && y + h > self.y
    }
}

crate::part!(CaptureInfo = "capture");

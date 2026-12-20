//! Layout rules: scales a compositor accepts, what makes a layout valid,
//! snapping a dragged output, and the presets Extend / Mirror / Only.

use spectra_core::model::{Output, OutputSetting, VideoMode};

/// The scale nearest `want` that gives whole logical pixels in 120ths (the
/// fractional-scale protocol's step; Hyprland refuses others and picks its
/// own). 0.25–4.
pub fn snap_scale(mode: &VideoMode, want: f64) -> f64 {
    let want = if want.is_finite() { want } else { 1.0 }.clamp(0.25, 4.0);
    let (w, h) = (i64::from(mode.width), i64::from(mode.height));
    if w <= 0 || h <= 0 {
        return want;
    }
    (30..=480_i64)
        .filter(|n| (w * 120) % n == 0 && (h * 120) % n == 0)
        .map(|n| n as f64 / 120.0)
        .min_by(|a, b| (a - want).abs().total_cmp(&(b - want).abs()))
        .unwrap_or(want)
}

/// Why a layout can't be applied.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Problem {
    NothingOn,
    Unknown(String),
    NoMode(String),
    MirrorOfItself(String),
    /// The mirrored output is off or mirrors another one itself.
    MirrorOfHidden(String, String),
    Overlap(String, String),
}

impl std::fmt::Display for Problem {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Problem::NothingOn => write!(f, "every display would be off"),
            Problem::Unknown(o) => write!(f, "{o} is not connected"),
            Problem::NoMode(o) => write!(f, "{o} has no resolution"),
            Problem::MirrorOfItself(o) => write!(f, "{o} cannot mirror itself"),
            Problem::MirrorOfHidden(o, m) => {
                write!(f, "{o} mirrors {m}, which is off or mirrors another")
            }
            Problem::Overlap(a, b) => write!(f, "{a} and {b} overlap"),
        }
    }
}

type Rect = (i32, i32, i32, i32);

fn rect(s: &OutputSetting) -> Rect {
    let (w, h) = s.logical();
    (s.x, s.y, w, h)
}

fn overlap(a: Rect, b: Rect) -> bool {
    a.0 < b.0 + b.2 && b.0 < a.0 + a.2 && a.1 < b.1 + b.3 && b.1 < a.1 + a.3
}

/// Checks a layout against the outputs connected now.
pub fn validate(settings: &[OutputSetting], outputs: &[Output]) -> Result<(), Problem> {
    for s in settings {
        if !outputs.iter().any(|o| o.name() == s.output) {
            return Err(Problem::Unknown(s.output.clone()));
        }
        if s.enabled && (s.mode.width <= 0 || s.mode.height <= 0) {
            return Err(Problem::NoMode(s.output.clone()));
        }
    }
    let placed: Vec<&OutputSetting> = settings.iter().filter(|s| s.placed()).collect();
    if placed.is_empty() {
        return Err(Problem::NothingOn);
    }
    for s in settings.iter().filter(|s| s.enabled) {
        if let Some(m) = &s.mirror {
            if *m == s.output {
                return Err(Problem::MirrorOfItself(s.output.clone()));
            }
            if !placed.iter().any(|p| p.output == *m) {
                return Err(Problem::MirrorOfHidden(s.output.clone(), m.clone()));
            }
        }
    }
    for (i, a) in placed.iter().enumerate() {
        for b in &placed[i + 1..] {
            if overlap(rect(a), rect(b)) {
                return Err(Problem::Overlap(a.output.clone(), b.output.clone()));
            }
        }
    }
    Ok(())
}

/// How close (logical pixels) an edge must come to snap.
pub const SNAP: i32 = 48;

/// The nearest of `cands` to `at` within `SNAP`.
fn nearest(at: i32, cands: impl Iterator<Item = i32>) -> Option<i32> {
    cands
        .filter(|c| (c - at).abs() <= SNAP)
        .min_by_key(|c| (c - at).abs())
}

/// Puts `moved` (dropped at its x/y) against the others: its edges snap to
/// theirs and to aligned tops, bottoms and centres; an overlap is pushed
/// out the short way; left floating it slides to the nearest one.
pub fn snap(settings: &mut [OutputSetting], moved: &str) {
    let Some(i) = settings
        .iter()
        .position(|s| s.output == moved && s.placed())
    else {
        return;
    };
    let others: Vec<Rect> = settings
        .iter()
        .enumerate()
        .filter(|(j, s)| *j != i && s.placed())
        .map(|(_, s)| rect(s))
        .collect();
    if others.is_empty() {
        return;
    }
    let (mut x, mut y, w, h) = rect(&settings[i]);
    let xs = others
        .iter()
        .flat_map(|o| [o.0 + o.2, o.0 - w, o.0, o.0 + o.2 - w]);
    if let Some(nx) = nearest(x, xs) {
        x = nx;
    }
    let ys = others
        .iter()
        .flat_map(|o| [o.1, o.1 + o.3 - h, o.1 + (o.3 - h) / 2, o.1 + o.3, o.1 - h]);
    if let Some(ny) = nearest(y, ys) {
        y = ny;
    }
    // Out of any overlap, the shortest way.
    for _ in 0..others.len() * 2 {
        let Some(o) = others.iter().find(|o| overlap((x, y, w, h), **o)) else {
            break;
        };
        let pushes = [
            (o.0 + o.2 - x, 0),
            (o.0 - w - x, 0),
            (0, o.1 + o.3 - y),
            (0, o.1 - h - y),
        ];
        let (dx, dy) = pushes
            .into_iter()
            .min_by_key(|(dx, dy)| dx.abs() + dy.abs())
            .unwrap_or_default();
        x += dx;
        y += dy;
    }
    // Touching none: slide to the nearest along the axis with the smaller gap.
    let touches = |x: i32, y: i32| {
        others
            .iter()
            .any(|o| x <= o.0 + o.2 && o.0 <= x + w && y <= o.1 + o.3 && o.1 <= y + h)
    };
    if !touches(x, y) {
        let gap = |o: &Rect| {
            let gx = (o.0 - (x + w)).max(x - (o.0 + o.2)).max(0);
            let gy = (o.1 - (y + h)).max(y - (o.1 + o.3)).max(0);
            (gx, gy)
        };
        if let Some(o) = others.iter().min_by_key(|o| {
            let (gx, gy) = gap(o);
            gx + gy
        }) {
            let (gx, gy) = gap(o);
            if gx > 0 {
                x = if x > o.0 { o.0 + o.2 } else { o.0 - w };
            }
            if gy > 0 {
                y = if y > o.1 { o.1 + o.3 } else { o.1 - h };
            }
        }
    }
    settings[i].x = x;
    settings[i].y = y;
}

/// The mode to turn an output on with: the one it runs, else its biggest
/// and fastest.
fn usable_mode(o: &Output) -> VideoMode {
    if o.now.mode.width > 0 {
        return o.now.mode.clone();
    }
    o.modes
        .iter()
        .max_by(|a, b| {
            (i64::from(a.width) * i64::from(a.height))
                .cmp(&(i64::from(b.width) * i64::from(b.height)))
                .then(a.refresh.total_cmp(&b.refresh))
        })
        .cloned()
        .unwrap_or_default()
}

fn on(o: &Output) -> OutputSetting {
    OutputSetting {
        enabled: true,
        mirror: None,
        mode: usable_mode(o),
        ..o.now.clone()
    }
}

/// Every output on, side by side left to right (in today's order, the ones
/// that were off last), tops aligned.
pub fn extend(outputs: &[Output]) -> Vec<OutputSetting> {
    let mut order: Vec<&Output> = outputs.iter().collect();
    order.sort_by_key(|o| (!o.now.placed(), o.now.x, o.now.y));
    let mut x = order
        .iter()
        .filter(|o| o.now.placed())
        .map(|o| o.now.x)
        .min()
        .unwrap_or(0);
    order
        .into_iter()
        .map(|o| {
            let mut s = on(o);
            s.x = x;
            s.y = 0;
            x += s.logical().0;
            s
        })
        .collect()
}

/// Every other output shows `main`.
pub fn mirror(outputs: &[Output], main: &str) -> Vec<OutputSetting> {
    outputs
        .iter()
        .map(|o| {
            let mut s = on(o);
            if o.name() != main {
                s.mirror = Some(main.to_string());
            }
            s
        })
        .collect()
}

/// Only `keep` on, the others off.
pub fn only(outputs: &[Output], keep: &str) -> Vec<OutputSetting> {
    outputs
        .iter()
        .map(|o| {
            if o.name() == keep {
                OutputSetting {
                    x: 0,
                    y: 0,
                    ..on(o)
                }
            } else {
                OutputSetting {
                    enabled: false,
                    mirror: None,
                    ..o.now.clone()
                }
            }
        })
        .collect()
}

#[cfg(test)]
#[path = "arrange_tests.rs"]
mod tests;

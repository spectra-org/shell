//! Output parsers for ddcutil and brightnessctl, and one detection pass.

use std::io;
use std::time::Duration;

use crate::{Backend, Runner};

/// Time limit for a read or write command.
pub const TIMEOUT: Duration = Duration::from_secs(5);
/// Time limit for `ddcutil detect`, which probes every bus and is slow.
pub const DETECT_TIMEOUT: Duration = Duration::from_secs(20);

/// `ddcutil detect --brief`: each `Display N` block's I2C bus and DRM
/// connector (`card<K>-<NAME>`) → (`<NAME>`, bus). `Invalid display` and
/// other blocks are skipped. A block with a bus but no usable connector
/// can't be mapped to a monitor: its bus is returned in the second list.
pub fn parse_ddcutil(out: &str) -> (Vec<(String, u32)>, Vec<u32>) {
    let mut found = Vec::new();
    let mut skipped = Vec::new();
    let mut block: Option<(Option<String>, Option<u32>)> = None;
    let mut flush = |b: Option<(Option<String>, Option<u32>)>| match b {
        Some((Some(name), Some(bus))) => found.push((name, bus)),
        Some((None, Some(bus))) => skipped.push(bus),
        _ => {}
    };
    for line in out.lines() {
        if !line.starts_with(char::is_whitespace) {
            if !line.trim().is_empty() {
                flush(block.take());
                block = line.starts_with("Display ").then_some((None, None));
            }
            continue;
        }
        let Some((name, bus)) = block.as_mut() else {
            continue;
        };
        let Some((key, value)) = line.trim().split_once(':') else {
            continue;
        };
        // ddcutil 1.x prints "DRM connector", 2.x "DRM_connector".
        match key.replace('_', " ").as_str() {
            "I2C bus" => {
                *bus = value
                    .trim()
                    .strip_prefix("/dev/i2c-")
                    .and_then(|b| b.parse().ok());
            }
            "DRM connector" => {
                *name = value
                    .trim()
                    .strip_prefix("card")
                    .and_then(|c| c.split_once('-'))
                    .filter(|(k, n)| k.chars().all(|c| c.is_ascii_digit()) && !n.is_empty())
                    .map(|(_, n)| n.to_string());
            }
            _ => {}
        }
    }
    flush(block);
    (found, skipped)
}

/// `ddcutil getvcp 10 --brief` → `VCP 10 C <cur> <max>` → (cur, max).
pub fn parse_getvcp(out: &str) -> Option<(u32, u32)> {
    out.lines().find_map(
        |l| match l.split_whitespace().collect::<Vec<_>>().as_slice() {
            ["VCP", _, "C", cur, max] => Some((cur.parse().ok()?, max.parse().ok()?)),
            _ => None,
        },
    )
}

/// `brightnessctl -m --class=backlight` → lines
/// `<dev>,backlight,<cur>,<pct>%,<max>` → (dev, cur, max).
pub fn parse_brightnessctl(out: &str) -> Vec<(String, u32, u32)> {
    out.lines()
        .filter_map(|l| {
            let f: Vec<&str> = l.trim().split(',').collect();
            match f.as_slice() {
                [dev, _, cur, _, max, ..] if !dev.is_empty() => {
                    Some((dev.to_string(), cur.parse().ok()?, max.parse().ok()?))
                }
                _ => None,
            }
        })
        .collect()
}

/// cur/max → 0-100, rounded. `None` for max 0.
pub fn percent(cur: u32, max: u32) -> Option<u8> {
    if max == 0 {
        return None;
    }
    let p = (u64::from(cur.min(max)) * 100 + u64::from(max) / 2) / u64::from(max);
    Some(p as u8)
}

/// Runs `argv` with the 5 s limit; a timeout becomes `TimedOut`.
pub async fn call(runner: &Runner, argv: Vec<String>) -> io::Result<String> {
    call_within(runner, argv, TIMEOUT).await
}

async fn call_within(runner: &Runner, argv: Vec<String>, limit: Duration) -> io::Result<String> {
    match spectra_core::rt::time::timeout(limit, runner(argv)).await {
        Ok(r) => r,
        Err(_) => Err(io::Error::new(
            io::ErrorKind::TimedOut,
            format!("timed out after {} s", limit.as_secs()),
        )),
    }
}

fn argv(parts: &[&str]) -> Vec<String> {
    parts.iter().map(|s| s.to_string()).collect()
}

/// A laptop panel (`eDP`, `LVDS`, `DSI`): backlight, not DDC.
pub fn is_panel(name: &str) -> bool {
    ["eDP", "LVDS", "DSI"].iter().any(|p| name.starts_with(p))
}

/// What one detection pass found.
#[derive(Debug, Default)]
pub struct Found {
    /// Controllable monitors with their backend and current value.
    pub monitors: Vec<(String, Backend, u8)>,
    /// Reported by `ddcutil detect` (allowed, on this bus) but not readable.
    pub unread: Vec<(String, u32)>,
    pub ddcutil_missing: bool,
    pub brightnessctl_missing: bool,
}

/// Detects both backends for the `allowed` monitors (Hyprland order) and
/// reads each value. Monitors outside `allowed` are never read.
pub async fn detect(
    runner: Runner,
    allowed: Vec<String>,
    sysfs: Option<&std::path::Path>,
) -> Found {
    let mut found = Found::default();
    let detect_argv = argv(&["ddcutil", "detect", "--brief"]);
    match call_within(&runner, detect_argv, DETECT_TIMEOUT).await {
        Ok(out) => {
            let (displays, skipped) = parse_ddcutil(&out);
            for bus in skipped {
                eprintln!("brightness: display on /dev/i2c-{bus} has no DRM connector; skipped");
            }
            for (name, bus) in displays {
                if !allowed.contains(&name) || found.monitors.iter().any(|m| m.0 == name) {
                    continue;
                }
                let b = bus.to_string();
                let read = argv(&["ddcutil", "--bus", &b, "getvcp", "10", "--brief"]);
                match call(&runner, read).await {
                    Ok(out) => {
                        match parse_getvcp(&out).and_then(|(c, m)| Some((percent(c, m)?, m))) {
                            Some((pct, max)) => {
                                found.monitors.push((name, Backend::Ddc { bus, max }, pct))
                            }
                            None => {
                                eprintln!("brightness: {name}: unreadable getvcp output {out:?}");
                                found.unread.push((name, bus));
                            }
                        }
                    }
                    Err(e) => {
                        eprintln!("brightness: {name}: reading brightness failed: {e}");
                        found.unread.push((name, bus));
                    }
                }
            }
        }
        Err(e) if e.kind() == io::ErrorKind::NotFound => found.ddcutil_missing = true,
        Err(e) => eprintln!("brightness: ddcutil detect failed: {e}"),
    }
    // Only a laptop panel has a backlight: skip brightnessctl without one.
    let panel = allowed
        .iter()
        .find(|n| is_panel(n) && !found.monitors.iter().any(|m| &m.0 == *n));
    let Some(panel) = panel else {
        return found;
    };
    // sysfs first: no command, and the raw maximum logind needs.
    if let Some(l) = sysfs.and_then(crate::backlight::sysfs::panel) {
        match percent(l.cur, l.max) {
            Some(pct) => found.monitors.push((
                panel.clone(),
                Backend::Backlight {
                    dev: l.dev,
                    max: l.max,
                },
                pct,
            )),
            None => eprintln!("brightness: {}: max brightness is 0", l.dev),
        }
        return found;
    }
    match call(&runner, argv(&["brightnessctl", "-m", "--class=backlight"])).await {
        Ok(out) => {
            if let Some((dev, cur, max)) = parse_brightnessctl(&out).into_iter().next() {
                match percent(cur, max) {
                    Some(pct) => {
                        found
                            .monitors
                            .push((panel.clone(), Backend::Backlight { dev, max }, pct))
                    }
                    None => eprintln!("brightness: {dev}: max brightness is 0"),
                }
            }
        }
        Err(e) if e.kind() == io::ErrorKind::NotFound => found.brightnessctl_missing = true,
        Err(e) => eprintln!("brightness: brightnessctl failed: {e}"),
    }
    found
}

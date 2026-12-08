//! sysfs: the panel's backlight (`class/backlight`) and the keyboard's
//! (`class/leds/*kbd_backlight*`), read and watched. inotify wakes on any
//! write to `brightness` (logind, brightnessctl, other tools); a change
//! the firmware makes on its own shows on the next write.

use std::io;
use std::mem::MaybeUninit;
use std::os::fd::OwnedFd;
use std::path::{Path, PathBuf};

use rustix::fs::inotify::{self, CreateFlags, WatchFlags};
use spectra_core::rt::io::Async;

/// One light: its sysfs name, value now and maximum.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Light {
    pub dev: String,
    pub cur: u32,
    pub max: u32,
}

fn num(p: &Path) -> Option<u32> {
    std::fs::read_to_string(p).ok()?.trim().parse().ok()
}

fn dir(root: &Path, class: &str, dev: &str) -> PathBuf {
    root.join("class").join(class).join(dev)
}

/// The light's value now: `actual_brightness` where there is one (the
/// panel), else `brightness`.
pub fn read(root: &Path, class: &str, dev: &str) -> Option<Light> {
    let d = dir(root, class, dev);
    let cur = num(&d.join("actual_brightness")).or_else(|| num(&d.join("brightness")))?;
    let max = num(&d.join("max_brightness")).filter(|m| *m > 0)?;
    Some(Light {
        dev: dev.to_string(),
        cur: cur.min(max),
        max,
    })
}

/// The lights of a class whose name passes `keep`, by name.
pub fn list(root: &Path, class: &str, keep: impl Fn(&str) -> bool) -> Vec<Light> {
    let Ok(entries) = std::fs::read_dir(root.join("class").join(class)) else {
        return Vec::new();
    };
    let mut names: Vec<String> = entries
        .flatten()
        .filter_map(|e| e.file_name().into_string().ok())
        .filter(|n| keep(n))
        .collect();
    names.sort();
    names.iter().filter_map(|n| read(root, class, n)).collect()
}

/// The panel's backlight: a firmware or platform one before a raw one
/// (`intel_backlight`, `amdgpu_bl0`), as brightnessctl picks.
pub fn panel(root: &Path) -> Option<Light> {
    let all = list(root, "backlight", |_| true);
    all.iter()
        .find(|l| !l.dev.starts_with("acpi_video"))
        .or(all.first())
        .cloned()
}

/// The keyboard's backlight.
pub fn keyboard(root: &Path) -> Option<Light> {
    list(root, "leds", |n| n.contains("kbd_backlight"))
        .into_iter()
        .next()
}

/// Wakes on a write to a light's files.
pub struct Watch(Async<OwnedFd>);

impl Watch {
    pub fn new(root: &Path, class: &str, dev: &str) -> io::Result<Watch> {
        let fd = inotify::init(CreateFlags::CLOEXEC | CreateFlags::NONBLOCK)?;
        let d = dir(root, class, dev);
        let mut any = false;
        for f in ["brightness", "actual_brightness", "brightness_hw_changed"] {
            any |= inotify::add_watch(&fd, d.join(f), WatchFlags::MODIFY).is_ok();
        }
        if !any {
            return Err(io::Error::new(io::ErrorKind::NotFound, "nothing to watch"));
        }
        Ok(Watch(Async::new(fd)?))
    }

    /// Waits for the next write; a burst counts once.
    pub async fn changed(&mut self) -> io::Result<()> {
        self.0.readable().await?;
        let mut buf = [MaybeUninit::<u8>::uninit(); 1024];
        loop {
            match rustix::io::read(self.0.get_ref(), &mut buf) {
                Ok((got, _)) if !got.is_empty() => {}
                Ok(_) | Err(rustix::io::Errno::AGAIN) => return Ok(()),
                Err(rustix::io::Errno::INTR) => {}
                Err(e) => return Err(e.into()),
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Duration;

    fn light(root: &Path, class: &str, dev: &str, cur: u32, max: u32, actual: bool) {
        let d = dir(root, class, dev);
        std::fs::create_dir_all(&d).unwrap();
        std::fs::write(d.join("brightness"), format!("{cur}\n")).unwrap();
        std::fs::write(d.join("max_brightness"), format!("{max}\n")).unwrap();
        if actual {
            std::fs::write(d.join("actual_brightness"), format!("{cur}\n")).unwrap();
        }
    }

    #[test]
    fn finds_the_panel_and_the_keyboard() {
        let t = tempfile::tempdir().unwrap();
        let r = t.path();
        assert_eq!(panel(r), None);
        light(r, "backlight", "acpi_video0", 5, 10, true);
        light(r, "backlight", "intel_backlight", 12000, 24000, true);
        light(r, "leds", "input3::capslock", 0, 1, false);
        light(r, "leds", "tpacpi::kbd_backlight", 1, 2, false);
        assert_eq!(
            panel(r),
            Some(Light {
                dev: "intel_backlight".into(),
                cur: 12000,
                max: 24000
            })
        );
        assert_eq!(keyboard(r).unwrap().dev, "tpacpi::kbd_backlight");
        assert_eq!(keyboard(r).unwrap().max, 2);
    }

    #[spectra_core::rt::test]
    async fn wakes_on_a_write() {
        let t = tempfile::tempdir().unwrap();
        let r = t.path();
        light(r, "backlight", "intel_backlight", 10, 100, true);
        let mut w = Watch::new(r, "backlight", "intel_backlight").unwrap();
        async fn wakes(w: &mut Watch) -> bool {
            spectra_core::rt::time::timeout(Duration::from_millis(300), w.changed())
                .await
                .is_ok()
        }
        assert!(!wakes(&mut w).await);
        std::fs::write(
            dir(r, "backlight", "intel_backlight").join("brightness"),
            "40\n",
        )
        .unwrap();
        assert!(wakes(&mut w).await);
    }
}

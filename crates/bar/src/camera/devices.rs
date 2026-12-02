//! The inotify adapter: wakes when any process opens or closes a
//! `/dev/video*` (or one comes or goes), so the `/proc` scan runs on a
//! change instead of every few seconds. Reads no event data beyond "something
//! happened".

use std::io;
use std::mem::MaybeUninit;
use std::os::fd::OwnedFd;
use std::path::{Path, PathBuf};

use rustix::fs::inotify::{self, CreateFlags, WatchFlags};
use spectra_core::rt::io::Async;

pub struct Devices {
    dir: PathBuf,
    fd: Async<OwnedFd>,
}

impl Devices {
    /// Watches `dir` (a devfs) for video devices coming and going, and each
    /// `video*` in it for opens and closes.
    pub fn new(dir: &Path) -> io::Result<Devices> {
        let fd = inotify::init(CreateFlags::CLOEXEC | CreateFlags::NONBLOCK)?;
        inotify::add_watch(&fd, dir, WatchFlags::CREATE | WatchFlags::DELETE)?;
        let d = Devices {
            dir: dir.to_path_buf(),
            fd: Async::new(fd)?,
        };
        d.watch_videos();
        Ok(d)
    }

    /// Waits for the next open, close, new or gone device; reads and drops
    /// whatever queued, and watches new devices.
    pub async fn changed(&mut self) -> io::Result<()> {
        self.fd.readable().await?;
        self.drain()?;
        self.watch_videos();
        Ok(())
    }

    /// Drops the queued events (a burst counts once).
    pub fn drain(&self) -> io::Result<()> {
        let mut buf = [MaybeUninit::<u8>::uninit(); 4096];
        loop {
            match rustix::io::read(self.fd.get_ref(), &mut buf) {
                Ok((got, _)) if !got.is_empty() => {}
                Ok(_) => return Ok(()),
                Err(rustix::io::Errno::AGAIN) => return Ok(()),
                Err(rustix::io::Errno::INTR) => {}
                Err(e) => return Err(e.into()),
            }
        }
    }

    /// Watching a file again is a no-op, so this runs after every change.
    fn watch_videos(&self) {
        let Ok(entries) = std::fs::read_dir(&self.dir) else {
            return;
        };
        for e in entries.flatten() {
            if e.file_name().to_str().is_some_and(is_video) {
                let _ = inotify::add_watch(
                    self.fd.get_ref(),
                    e.path(),
                    WatchFlags::OPEN | WatchFlags::CLOSE,
                );
            }
        }
    }
}

fn is_video(name: &str) -> bool {
    name.strip_prefix("video")
        .is_some_and(|n| !n.is_empty() && n.bytes().all(|b| b.is_ascii_digit()))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Duration;

    use spectra_core::rt::time::timeout;

    async fn wakes(d: &mut Devices) -> bool {
        timeout(Duration::from_millis(500), d.changed())
            .await
            .is_ok()
    }

    #[spectra_core::rt::test]
    async fn wakes_on_open_close_and_new_devices_only() {
        let t = tempfile::tempdir().unwrap();
        let dev = t.path();
        std::fs::write(dev.join("video0"), "").unwrap();
        std::fs::write(dev.join("null"), "").unwrap();
        let mut d = Devices::new(dev).unwrap();

        assert!(!wakes(&mut d).await, "quiet");
        drop(std::fs::File::open(dev.join("null")).unwrap());
        assert!(!wakes(&mut d).await, "not a video device");
        drop(std::fs::File::open(dev.join("video0")).unwrap());
        assert!(wakes(&mut d).await, "open and close");
        assert!(!wakes(&mut d).await, "the burst counted once");

        std::fs::write(dev.join("video2"), "").unwrap();
        assert!(wakes(&mut d).await, "a new device");
        d.drain().unwrap();
        drop(std::fs::File::open(dev.join("video2")).unwrap());
        assert!(wakes(&mut d).await, "the new device is watched");
    }

    #[test]
    fn only_video_devices() {
        assert!(is_video("video0"));
        assert!(is_video("video12"));
        assert!(!is_video("video"));
        assert!(!is_video("video-not"));
        assert!(!is_video("null"));
    }
}

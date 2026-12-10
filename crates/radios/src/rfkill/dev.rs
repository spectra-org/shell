//! /dev/rfkill: read for every switch and its changes, written to block.
//! `SPECTRA_RFKILL` moves it (a check points it at a missing path, so it
//! never blocks the real radios).

use std::io::{self, Write};
use std::mem::MaybeUninit;
use std::os::unix::fs::OpenOptionsExt;
use std::path::PathBuf;

use spectra_core::rt::io::Async;

use super::{EVENT_SIZE, Kind, Switch, Switches, change_all};

pub fn path() -> PathBuf {
    std::env::var_os("SPECTRA_RFKILL")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from("/dev/rfkill"))
}

pub struct Device {
    fd: Async<std::fs::File>,
    switches: Switches,
}

impl Device {
    pub fn open() -> io::Result<Device> {
        let f = std::fs::OpenOptions::new()
            .read(true)
            .custom_flags(rustix::fs::OFlags::NONBLOCK.bits() as i32)
            .open(path())?;
        Ok(Device {
            fd: Async::new(f)?,
            switches: Switches::default(),
        })
    }

    /// Reads what queued (the kernel lists every switch on open) and
    /// returns the switches then.
    pub fn read(&mut self) -> io::Result<Vec<Switch>> {
        // One event per read; a bigger buffer gets the v2 layout's extra byte.
        let mut buf = [MaybeUninit::<u8>::uninit(); 64];
        loop {
            match rustix::io::read(self.fd.get_ref(), &mut buf) {
                Ok((got, _)) if !got.is_empty() => {
                    self.switches.apply(got);
                }
                Ok(_) => break,
                Err(rustix::io::Errno::AGAIN) => break,
                Err(rustix::io::Errno::INTR) => {}
                Err(e) => return Err(e.into()),
            }
        }
        Ok(self.switches.list())
    }

    /// Waits for the next change and returns the switches then.
    pub async fn next(&mut self) -> io::Result<Vec<Switch>> {
        self.fd.readable().await?;
        self.read()
    }
}

/// Soft-blocks or unblocks every switch of `kind` (`None`: all).
pub fn block(kind: Option<Kind>, blocked: bool) -> io::Result<()> {
    let mut f = std::fs::OpenOptions::new().write(true).open(path())?;
    let ev = change_all(kind, blocked);
    let n = f.write(&ev)?;
    if n != EVENT_SIZE {
        return Err(io::Error::other(format!("short rfkill write ({n} bytes)")));
    }
    Ok(())
}

//! Whether the lock asks for a finger: fprintd is asked (on the system
//! bus) for a default reader and the user's enrolled fingers at start and
//! again each time the shell reports locked (a finger enrolled meanwhile
//! counts at the next lock); logind's `LidClosed` is followed while it
//! runs. Published as `state.lock_fingerprint`. The shell runs the PAM
//! conversation; a call that fails or is denied is `unknown`, and then
//! pam_fprintd's own failure tells the shell.

pub mod fprintd;

use std::future::Future;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{FingerprintMode, FingerprintReader, LockFingerprint};
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::timeout;

/// How long one probe may take (a hung system bus or a slow activation).
pub const PROBE_WAIT: Duration = Duration::from_secs(3);

/// What fprintd answered for this user (the port's result).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Probe {
    /// A default reader and at least one enrolled finger.
    Ready,
    /// No fprintd on the bus, or no reader.
    NoReader,
    /// A reader, but no finger enrolled for this user.
    NoFinger,
    /// The call failed or was denied (polkit), or took too long.
    Failed,
}

impl Probe {
    pub fn reader(self) -> FingerprintReader {
        match self {
            Probe::Ready => FingerprintReader::Available,
            Probe::NoReader | Probe::NoFinger => FingerprintReader::Unavailable,
            Probe::Failed => FingerprintReader::Unknown,
        }
    }
}

/// Publishes `LockFingerprint`. `probe` asks fprintd once; `lid` yields
/// logind's lid state (the current one first, then changes), `None`
/// without logind. Never fails: no fprintd is an answer, not an error.
pub async fn run<P, F, L>(bus: Bus, mode: FingerprintMode, probe: P, lid: L) -> anyhow::Result<()>
where
    P: Fn() -> F,
    F: Future<Output = Probe>,
    L: Future<Output = Option<mpsc::Receiver<bool>>>,
{
    let mut state = LockFingerprint::default();
    if mode == FingerprintMode::Off {
        bus.publish(Event::slice(state));
        return Ok(());
    }
    let mut rx = bus.subscribe();
    state.reader = FingerprintReader::Unknown;
    bus.publish(Event::slice(state));
    let ask = async || timeout(PROBE_WAIT, probe()).await.unwrap_or(Probe::Failed);
    let (first, lid) = spectra_core::rt::future::zip(ask(), lid).await;
    let mut lid = lid;
    let set = |s: &mut LockFingerprint, next: LockFingerprint| {
        if *s != next {
            *s = next;
            bus.publish(Event::slice(next));
        }
    };
    let next = LockFingerprint {
        reader: first.reader(),
        ..state
    };
    set(&mut state, next);
    loop {
        let lid_next = async {
            match lid.as_mut() {
                Some(l) => l.recv().await,
                None => std::future::pending().await,
            }
        };
        spectra_core::select! {
            ev = rx.recv() => match ev {
                Ok(Event::LockChanged(true)) => {
                    let next = LockFingerprint { reader: ask().await.reader(), ..state };
                    set(&mut state, next);
                }
                Ok(_) => {}
                Err(RecvError::Lagged(_)) => {}
                Err(RecvError::Closed) => return Ok(()),
            },
            l = lid_next => match l {
                Some(closed) => {
                    let next = LockFingerprint { lid_closed: closed, ..state };
                    set(&mut state, next);
                }
                None => lid = None,
            },
        }
    }
}

#[cfg(test)]
mod tests;

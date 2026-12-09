//! Whether the lock asks for a finger: fprintd is asked (on the system
//! bus) for a default reader and the user's enrolled fingers at start and
//! again each time the shell reports locked (a finger enrolled meanwhile
//! counts at the next lock); logind's `LidClosed`, the readers' signals and
//! the shell's screens-off idle report are followed while it runs.
//! Published as `state.lock_fingerprint`. The shell runs the PAM
//! conversation; a call that fails or is denied is `unknown`, and then
//! pam_fprintd's own failure tells the shell.

pub mod fprintd;

use std::future::Future;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{FingerprintMode, FingerprintReader, IdleStage, LockFingerprint};
use spectra_core::protocol::ClientMsg;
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

/// What a reader says while someone verifies on it (signals only).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Reading {
    /// `finger-present` changed: a finger is on the reader or left it.
    Present(bool),
    /// `VerifyStatus("verify-no-match")`: one try used.
    NoMatch,
}

/// The adapters' streams, each `None` when its bus is not there: logind's
/// lid (the current state first, then changes) and the reader's signals.
#[derive(Default)]
pub struct Watches {
    pub lid: Option<mpsc::Receiver<bool>>,
    pub readings: Option<mpsc::Receiver<Reading>>,
}

/// The real adapters: logind and fprintd on the system bus.
pub async fn watches() -> Watches {
    let (lid, readings) =
        spectra_core::rt::future::zip(crate::logind::lid(), fprintd::watch()).await;
    Watches { lid, readings }
}

async fn recv_or_wait<T>(r: &mut Option<mpsc::Receiver<T>>) -> Option<T> {
    match r.as_mut() {
        Some(r) => r.recv().await,
        None => std::future::pending().await,
    }
}

/// Publishes `LockFingerprint`. `probe` asks fprintd once. Never fails:
/// no fprintd is an answer, not an error.
pub async fn run<P, F, W>(
    bus: Bus,
    mode: FingerprintMode,
    probe: P,
    watches: W,
) -> anyhow::Result<()>
where
    P: Fn() -> F,
    F: Future<Output = Probe>,
    W: Future<Output = Watches>,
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
    let (first, w) = spectra_core::rt::future::zip(ask(), watches).await;
    let Watches {
        mut lid,
        mut readings,
    } = w;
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
        spectra_core::select! {
            ev = rx.recv() => match ev {
                Ok(Event::Client(ClientMsg::Idle { stage: IdleStage::ScreensOff, idle })) => {
                    let next = LockFingerprint { screens_off: idle, ..state };
                    set(&mut state, next);
                }
                Ok(Event::LockChanged(true)) => {
                    let next = LockFingerprint { reader: ask().await.reader(), ..state };
                    set(&mut state, next);
                }
                Ok(_) => {}
                Err(RecvError::Lagged(_)) => {}
                Err(RecvError::Closed) => return Ok(()),
            },
            l = recv_or_wait(&mut lid) => match l {
                Some(closed) => {
                    let next = LockFingerprint { lid_closed: closed, ..state };
                    set(&mut state, next);
                }
                None => lid = None,
            },
            r = recv_or_wait(&mut readings) => match r {
                Some(Reading::Present(p)) => {
                    let next = LockFingerprint { finger_present: p, ..state };
                    set(&mut state, next);
                }
                Some(Reading::NoMatch) => {
                    let next = LockFingerprint { no_matches: state.no_matches.wrapping_add(1), ..state };
                    set(&mut state, next);
                }
                None => readings = None,
            },
        }
    }
}

#[cfg(test)]
mod tests;

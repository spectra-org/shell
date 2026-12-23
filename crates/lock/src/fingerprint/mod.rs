//! Whether the lock asks for a finger: fprintd is asked (on the system
//! bus) for a default reader and the user's enrolled fingers at start and
//! again each time the shell reports locked (a finger enrolled meanwhile
//! counts at the next lock); logind's `LidClosed`, the readers' signals and
//! the shell's screens-off idle report are followed while it runs, and
//! logind's `PrepareForSleep` (the reader stops before a sleep). A reader
//! that was there and goes missing (after a wake, a restart of fprintd or a
//! lost reader) is asked for again with a growing pause while locked; once
//! it answers, `rearm` grows and the shell starts its limits over.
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
use spectra_core::rt::time::{Instant, sleep_until, timeout};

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
    /// `verify-disconnected` or `verify-unknown-error`: the reader went
    /// away under the conversation (a resume re-plugs it).
    Lost,
}

/// The adapters' streams, each `None` when its bus is not there: logind's
/// lid (the current state first, then changes) and `PrepareForSleep`,
/// fprintd's bus name (true: it (re)started, false: it left) and the
/// reader's signals.
#[derive(Default)]
pub struct Watches {
    pub lid: Option<mpsc::Receiver<bool>>,
    pub readings: Option<mpsc::Receiver<Reading>>,
    pub sleep: Option<mpsc::Receiver<bool>>,
    pub fprintd: Option<mpsc::Receiver<bool>>,
}

/// The real adapters: logind and fprintd on the system bus.
pub async fn watches() -> Watches {
    let ((lid, sleep), (readings, fprintd)) = spectra_core::rt::future::zip(
        spectra_core::rt::future::zip(crate::logind::lid(), crate::logind::sleeping()),
        spectra_core::rt::future::zip(fprintd::watch(), fprintd::presence()),
    )
    .await;
    Watches {
        lid,
        readings,
        sleep,
        fprintd,
    }
}

/// The pauses between asking again for a reader that was there and is
/// missing (after a wake, a restart of fprintd or a lost reader): a
/// resumed reader is usually back within a second, a re-plugged USB one can
/// take seconds (about 30 s in all); then it rests until the next lock or wake.
pub const RETRY: [Duration; 7] = [
    Duration::from_millis(250),
    Duration::from_millis(500),
    Duration::from_secs(1),
    Duration::from_secs(2),
    Duration::from_secs(4),
    Duration::from_secs(8),
    Duration::from_secs(16),
];

/// `sleeping` without the wake's signal ends after this. The clock stands
/// still while the machine sleeps, so only a lost signal or a cancelled
/// sleep ever reaches it.
pub const SLEEP_MAX: Duration = Duration::from_secs(30);

async fn recv_or_wait<T>(r: &mut Option<mpsc::Receiver<T>>) -> Option<T> {
    match r.as_mut() {
        Some(r) => r.recv().await,
        None => std::future::pending().await,
    }
}

async fn until(at: Option<Instant>) {
    match at {
        Some(at) => sleep_until(at).await,
        None => std::future::pending().await,
    }
}

/// Asking again for a reader that went missing: which pause comes next.
#[derive(Clone, Copy)]
struct Recovery {
    next: usize,
    at: Instant,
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
        mut sleep,
        mut fprintd,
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
    // A reader was there since the start: one missing later is a gap worth
    // asking again about (a machine without one is never asked again).
    let mut seen = first == Probe::Ready;
    let mut locked = false;
    let mut recovery: Option<Recovery> = None;
    let mut sleep_ends: Option<Instant> = None;
    // Asks fprintd; with `recovering`, a reader back rearms the shell and a
    // missing one is asked again after the next pause.
    let check = async |state: &mut LockFingerprint,
                       recovery: &mut Option<Recovery>,
                       seen: &mut bool,
                       recovering: bool,
                       next: usize| {
        let p = ask().await;
        let mut s = LockFingerprint {
            reader: p.reader(),
            ..*state
        };
        if p == Probe::Ready {
            if recovering {
                s.rearm = s.rearm.wrapping_add(1);
            }
            *seen = true;
            *recovery = None;
        } else if *seen && next < RETRY.len() {
            *recovery = Some(Recovery {
                next: next + 1,
                at: Instant::now() + RETRY[next],
            });
        } else {
            *recovery = None;
        }
        set(state, s);
    };
    loop {
        spectra_core::select! {
            ev = rx.recv() => {
                match ev {
                    Ok(Event::Client(ClientMsg::Idle { stage: IdleStage::ScreensOff, idle })) => {
                        let next = LockFingerprint { screens_off: idle, ..state };
                        set(&mut state, next);
                    }
                    Ok(Event::LockChanged(true)) => {
                        locked = true;
                        check(&mut state, &mut recovery, &mut seen, false, 0).await;
                    }
                    Ok(Event::LockChanged(false)) => {
                        locked = false;
                        recovery = None;
                    }
                    Ok(_) => {}
                    Err(RecvError::Lagged(_)) => {}
                    Err(RecvError::Closed) => return Ok(()),
                }
            }
            l = recv_or_wait(&mut lid) => {
                match l {
                    Some(closed) => {
                        let next = LockFingerprint { lid_closed: closed, ..state };
                        set(&mut state, next);
                    }
                    None => lid = None,
                }
            }
            s = recv_or_wait(&mut sleep) => {
                match s {
                    Some(going) => {
                        sleep_ends = going.then(|| Instant::now() + SLEEP_MAX);
                        let next = LockFingerprint { sleeping: going, ..state };
                        set(&mut state, next);
                        if !going && locked {
                            check(&mut state, &mut recovery, &mut seen, true, 0).await;
                        }
                    }
                    None => sleep = None,
                }
            }
            _ = until(sleep_ends) => {
                sleep_ends = None;
                let next = LockFingerprint { sleeping: false, ..state };
                set(&mut state, next);
            }
            f = recv_or_wait(&mut fprintd) => {
                match f {
                    Some(true) if locked => {
                        check(&mut state, &mut recovery, &mut seen, true, 0).await;
                    }
                    Some(_) => {}
                    None => fprintd = None,
                }
            }
            _ = until(recovery.map(|r| r.at)) => {
                let next = recovery.map_or(RETRY.len(), |r| r.next);
                check(&mut state, &mut recovery, &mut seen, true, next).await;
            }
            r = recv_or_wait(&mut readings) => {
                match r {
                    Some(Reading::Present(p)) => {
                        let next = LockFingerprint { finger_present: p, ..state };
                        set(&mut state, next);
                    }
                    Some(Reading::NoMatch) => {
                        let next = LockFingerprint { no_matches: state.no_matches.wrapping_add(1), ..state };
                        set(&mut state, next);
                        // The reader runs with the screens off: show the failure.
                        if locked && state.screens_off {
                            bus.publish(Event::WakeScreens);
                        }
                    }
                    Some(Reading::Lost) if locked => {
                        check(&mut state, &mut recovery, &mut seen, true, 0).await;
                    }
                    Some(Reading::Lost) => {}
                    None => readings = None,
                }
            }
        }
    }
}

#[cfg(test)]
mod tests;

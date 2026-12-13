//! The page's session with fprintd: the shell's `fingerprint` messages
//! in, `state.fingerprint` out. One reader, one claim at a time; the claim
//! is held only while enrolling or deleting.

mod reader;
pub mod status;

use std::future::Future;
use std::path::PathBuf;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{
    EnrollError, EnrollProgress, EnrollReader, EnrolledFinger, FingerprintEnroll, FingerprintOp,
};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::stream::StreamExt;
use spectra_core::rt::sync::broadcast::{self, error::RecvError};
use spectra_fprintd::{EnrollStatusStream, Failure, is_finger};

use crate::dates::{self, Dates};
use reader::{CALL_WAIT, Reader, within};
use status::Step;

/// Runs until the bus closes. `connect` opens the system bus (a private
/// one in tests); it is called at the page's first message.
pub async fn run<C, F>(
    bus: Bus,
    mut rx: broadcast::Receiver<Event>,
    enable: bool,
    dates: PathBuf,
    connect: C,
) -> anyhow::Result<()>
where
    C: Fn() -> F,
    F: Future<Output = zbus::Result<zbus::Connection>>,
{
    let mut s = Session {
        bus,
        state: FingerprintEnroll {
            enable,
            ..Default::default()
        },
        conn: None,
        reader: None,
        statuses: None,
        locked: false,
        holding: false,
        dates: Dates::load(dates),
    };
    s.publish();
    if !enable {
        return Ok(());
    }
    // Settings lists Fingerprints only with a reader; opening it claims nothing.
    s.ensure(&connect).await;
    s.publish();
    loop {
        spectra_core::select! {
            ev = rx.recv() => match ev {
                Ok(Event::Client(ClientMsg::Fingerprint { op, finger })) => {
                    s.op(op, finger, &connect).await;
                }
                Ok(Event::LockChanged(locked)) => {
                    s.locked = locked;
                    if locked && s.reader.as_ref().is_some_and(Reader::claimed) {
                        s.end_enroll().await;
                        s.state.enroll = None;
                        s.publish();
                    }
                }
                Ok(Event::Flush) => {
                    s.end_enroll().await;
                    s.publish();
                }
                Ok(_) | Err(RecvError::Lagged(_)) => {}
                Err(RecvError::Closed) => {
                    s.end_enroll().await;
                    return Ok(());
                }
            },
            st = next_status(&mut s.statuses) => match st {
                Some((result, done)) => s.on_status(&result, done).await,
                None => s.statuses = None,
            },
        }
    }
}

async fn next_status(s: &mut Option<EnrollStatusStream>) -> Option<(String, bool)> {
    let Some(stream) = s.as_mut() else {
        return std::future::pending().await;
    };
    loop {
        let sig = stream.next().await?;
        if let Ok(a) = sig.args() {
            return Some((a.result().to_string(), *a.done()));
        }
    }
}

struct Session {
    bus: Bus,
    state: FingerprintEnroll,
    conn: Option<zbus::Connection>,
    reader: Option<Reader>,
    statuses: Option<EnrollStatusStream>,
    locked: bool,
    /// The daemon is told to wait for a release before it stops.
    holding: bool,
    dates: Dates,
}

impl Session {
    fn publish(&self) {
        self.bus.publish(Event::slice(self.state.clone()));
    }

    fn hold(&mut self, on: bool) {
        if self.holding != on {
            self.holding = on;
            self.bus.publish(Event::FlushHold(on));
        }
    }

    async fn op<C, F>(&mut self, op: FingerprintOp, finger: Option<String>, connect: &C)
    where
        C: Fn() -> F,
        F: Future<Output = zbus::Result<zbus::Connection>>,
    {
        let finger = finger.filter(|f| is_finger(f));
        match op {
            FingerprintOp::Open => {
                self.state.open = self.state.open.wrapping_add(1);
                self.state.open_finger = finger;
                self.publish();
            }
            FingerprintOp::Refresh => {
                self.state.working = true;
                self.publish();
                if self.ensure(connect).await {
                    self.list().await;
                }
                self.state.rev = self.state.rev.wrapping_add(1);
                self.state.working = false;
                self.publish();
            }
            FingerprintOp::Enroll => match finger {
                Some(f) if !self.locked => self.enroll(f, connect).await,
                _ => eprintln!("fingerprint: enroll refused (locked, or not a finger)"),
            },
            FingerprintOp::Stop => {
                self.end_enroll().await;
                self.state.enroll = None;
                self.publish();
            }
            FingerprintOp::Delete => match finger {
                Some(f) if !self.locked => self.delete(Some(f), connect).await,
                _ => eprintln!("fingerprint: delete refused (locked, or not a finger)"),
            },
            FingerprintOp::DeleteAll if !self.locked => self.delete(None, connect).await,
            FingerprintOp::DeleteAll => {}
            FingerprintOp::Close => {
                self.end_enroll().await;
                self.state.enroll = None;
                self.state.error = None;
                self.state.open_finger = None;
                self.publish();
            }
        }
    }

    /// The reader, opened once; false (and `reader` says why) without one.
    async fn ensure<C, F>(&mut self, connect: &C) -> bool
    where
        C: Fn() -> F,
        F: Future<Output = zbus::Result<zbus::Connection>>,
    {
        if self.reader.is_some() {
            return true;
        }
        if self.conn.is_none() {
            match within(CALL_WAIT, connect()).await {
                Ok(c) => self.conn = Some(c),
                Err(e) => {
                    eprintln!("fingerprint: no system bus: {e}");
                    self.state.reader = EnrollReader::NoFprintd;
                    return false;
                }
            }
        }
        let conn = self.conn.as_ref().expect("connected above");
        match Reader::open(conn).await {
            Ok(r) => {
                let (name, scan) = r.about().await;
                self.state.device = name;
                self.state.scan_type = scan;
                self.state.reader = EnrollReader::Ready;
                self.reader = Some(r);
                true
            }
            Err(e) => {
                self.state.reader = match spectra_fprintd::failure(&e) {
                    Failure::NoService => EnrollReader::NoFprintd,
                    Failure::NoReader => EnrollReader::None,
                    _ => {
                        eprintln!("fingerprint: fprintd: {e}");
                        EnrollReader::Unknown
                    }
                };
                false
            }
        }
    }

    /// Reads the fingers into the state (dates from Spectra's file).
    async fn list(&mut self) {
        let Some(r) = self.reader.as_ref() else {
            return;
        };
        match r.fingers().await {
            Ok(fingers) => {
                self.dates.keep(&fingers);
                self.state.fingers = fingers
                    .into_iter()
                    .map(|f| EnrolledFinger {
                        added: self.dates.get(&f),
                        finger: f,
                    })
                    .collect();
            }
            Err(e) => self.failed(&e),
        }
    }

    /// A failed call: the error the page shows; a vanished fprintd or
    /// reader is asked for anew at the next message.
    fn failed(&mut self, e: &zbus::Error) {
        let f = spectra_fprintd::failure(e);
        self.state.error = Some(match f {
            Failure::Busy => EnrollError::Busy,
            Failure::Denied => EnrollError::Permission,
            Failure::NoService | Failure::NoReader => {
                self.reader = None;
                self.state.reader = if f == Failure::NoService {
                    EnrollReader::NoFprintd
                } else {
                    EnrollReader::None
                };
                self.state.enroll = None;
                return;
            }
            Failure::NoFingers | Failure::Other => {
                eprintln!("fingerprint: fprintd: {e}");
                EnrollError::Failed
            }
        });
    }

    async fn enroll<C, F>(&mut self, finger: String, connect: &C)
    where
        C: Fn() -> F,
        F: Future<Output = zbus::Result<zbus::Connection>>,
    {
        self.end_enroll().await;
        self.state.error = None;
        self.state.enroll = Some(EnrollProgress {
            finger: finger.clone(),
            ..Default::default()
        });
        self.state.working = true;
        self.publish();
        if self.ensure(connect).await {
            self.hold(true);
            let r = self.reader.as_mut().expect("ensured");
            let started = async {
                r.claim().await?;
                let stages = r.stages().await;
                let statuses = r.statuses().await?;
                r.enroll(&finger).await?;
                Ok::<_, zbus::Error>((stages, statuses))
            }
            .await;
            match started {
                Ok((stages, statuses)) => {
                    if let Some(p) = self.state.enroll.as_mut() {
                        p.stages = stages;
                    }
                    self.statuses = Some(statuses);
                }
                Err(e) => {
                    self.end_enroll().await;
                    self.failed(&e);
                }
            }
        } else {
            self.state.enroll = None;
        }
        self.state.working = false;
        self.publish();
    }

    async fn on_status(&mut self, result: &str, done: bool) {
        let Some(p) = self.state.enroll.as_mut() else {
            return;
        };
        match status::apply(p, result, done) {
            Step::Go => {}
            Step::Completed => {
                let f = p.finger.clone();
                self.dates.add(&f, dates::now());
                self.end_enroll().await;
                self.list().await;
            }
            Step::Ended(e) => {
                self.end_enroll().await;
                self.state.error = Some(e);
            }
        }
        self.publish();
    }

    /// Stops a running enroll and releases the reader (also after an
    /// enroll that ended: fprintd wants EnrollStop either way).
    async fn end_enroll(&mut self) {
        if let Some(r) = self.reader.as_mut() {
            if self.statuses.take().is_some() {
                r.enroll_stop().await;
            }
            r.release().await;
        }
        self.statuses = None;
        self.hold(false);
    }

    async fn delete<C, F>(&mut self, finger: Option<String>, connect: &C)
    where
        C: Fn() -> F,
        F: Future<Output = zbus::Result<zbus::Connection>>,
    {
        self.end_enroll().await;
        self.state.enroll = None;
        self.state.error = None;
        self.state.working = true;
        self.publish();
        if self.ensure(connect).await {
            self.hold(true);
            let r = self.reader.as_mut().expect("ensured");
            let done = async {
                r.claim().await?;
                r.delete(finger.as_deref()).await
            }
            .await;
            self.end_enroll().await;
            match done {
                Ok(()) => self.list().await,
                Err(e) => self.failed(&e),
            }
        }
        self.state.working = false;
        self.publish();
    }
}

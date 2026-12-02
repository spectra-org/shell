//! Clips: a replay buffer of the game's monitor while a game session
//! lives (`[gaming.clips]`); `clip_save` writes the last `length_s` into
//! `dir`. Started and ended with the session, restarted when the game
//! moves to another monitor; a recorder that dies is not restarted until
//! the next session (its error shows in `state.clips`).

use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::{Duration, SystemTime};

use spectra_core::bus::{Bus, Event};
use spectra_core::model::ClipsInfo;
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::time::Instant;

use crate::recorder::{Exit, Recorder, Recording, ReplayJob};

/// The saved file is looked for this long after a save.
const SAVE_LOOK: Duration = Duration::from_secs(3);
const FPS: u32 = 60;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Config {
    pub enable: bool,
    pub length_s: u32,
    pub dir: PathBuf,
}

struct Running {
    rec: Box<dyn Recording>,
    monitor: String,
}

struct Clips {
    bus: Bus,
    cfg: Config,
    recorder: Arc<dyn Recorder>,
    run: Option<Running>,
    session: bool,
    monitor: Option<String>,
    /// The recorder failed this session: not started again until the next.
    failed: bool,
    look_at: Option<Instant>,
    info: ClipsInfo,
}

pub fn run(
    bus: Bus,
    cfg: Config,
    recorder: Arc<dyn Recorder>,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let info = ClipsInfo {
            enable: cfg.enable,
            length_s: cfg.length_s,
            ..Default::default()
        };
        let mut c = Clips {
            bus,
            cfg,
            recorder,
            run: None,
            session: false,
            monitor: None,
            failed: false,
            look_at: None,
            info,
        };
        c.publish();
        loop {
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::GameSessionChanged(s)) => {
                        if s.is_none() {
                            c.failed = false;
                        }
                        c.session = s.is_some();
                        c.sync();
                    }
                    Ok(Event::GameChanged(Some(g))) => {
                        c.monitor = Some(g.monitor);
                        c.sync();
                    }
                    Ok(Event::Client(ClientMsg::ClipSave)) => c.save(),
                    Ok(_) => {}
                    Err(RecvError::Lagged(n)) => eprintln!("clips: bus lagged, skipped {n} events"),
                    Err(RecvError::Closed) => return Ok(()),
                },
                exit = exited(&mut c.run) => c.on_exit(exit),
                () = reached(c.look_at) => c.find_saved(),
            }
        }
    }
}

async fn exited(run: &mut Option<Running>) -> Exit {
    match run {
        Some(r) => r.rec.wait().await,
        None => std::future::pending().await,
    }
}

async fn reached(at: Option<Instant>) {
    match at {
        Some(at) => spectra_core::rt::time::sleep_until(at).await,
        None => std::future::pending().await,
    }
}

impl Clips {
    fn publish(&self) {
        self.bus.publish(Event::slice(self.info.clone()));
    }

    fn set(&mut self, f: impl FnOnce(&mut ClipsInfo)) {
        let before = self.info.clone();
        f(&mut self.info);
        if self.info != before {
            self.publish();
        }
    }

    /// Starts, moves or ends the buffer to match the session.
    fn sync(&mut self) {
        let want = self.cfg.enable && self.session && !self.failed;
        let target = self.monitor.clone().filter(|_| want);
        if self.run.as_ref().map(|r| &r.monitor) == target.as_ref() {
            return;
        }
        if let Some(mut r) = self.run.take() {
            // Nothing is kept unless saved; dropping it kills it.
            let _ = r.rec.stop();
        }
        let Some(monitor) = target else {
            self.set(|i| i.active = false);
            return;
        };
        let _ = std::fs::create_dir_all(&self.cfg.dir);
        let job = ReplayJob {
            monitor: monitor.clone(),
            fps: FPS,
            length_s: self.cfg.length_s,
            sound: true,
            dir: self.cfg.dir.clone(),
        };
        match self.recorder.start_replay(job) {
            Ok(rec) => {
                self.run = Some(Running { rec, monitor });
                self.set(|i| {
                    i.active = true;
                    i.error = None;
                });
            }
            Err(e) => {
                eprintln!("clips: cannot start the replay buffer: {e}");
                self.failed = true;
                let why = format!("cannot start {}: {e}", self.recorder.name());
                self.set(|i| {
                    i.active = false;
                    i.error = Some(why);
                });
            }
        }
    }

    fn on_exit(&mut self, exit: Exit) {
        self.run = None;
        self.failed = true;
        eprintln!("clips: the replay buffer exited with {}", exit.detail);
        self.set(|i| {
            i.active = false;
            i.error = Some(format!("the replay buffer exited with {}", exit.detail));
        });
    }

    fn save(&mut self) {
        let Some(r) = &mut self.run else {
            eprintln!("clips: save asked with no replay buffer running");
            return;
        };
        match r.rec.save() {
            Ok(()) => self.look_at = Some(Instant::now() + SAVE_LOOK),
            Err(e) => eprintln!("clips: cannot save: {e}"),
        }
    }

    fn find_saved(&mut self) {
        self.look_at = None;
        let name = newest(&self.cfg.dir, SystemTime::now());
        if name.is_none() {
            eprintln!("clips: no saved clip found in {}", self.cfg.dir.display());
        }
        self.set(|i| i.saved = name);
    }
}

/// The newest file in `dir` written in the last 30 s.
fn newest(dir: &Path, now: SystemTime) -> Option<String> {
    std::fs::read_dir(dir)
        .ok()?
        .flatten()
        .filter_map(|e| {
            let t = e.metadata().ok()?.modified().ok()?;
            let fresh = now.duration_since(t).unwrap_or_default() < Duration::from_secs(30);
            fresh.then(|| (t, e.file_name().to_string_lossy().into_owned()))
        })
        .max()
        .map(|(_, n)| n)
}

#[cfg(test)]
mod tests;

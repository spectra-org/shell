use std::io;
use std::sync::Mutex;

use spectra_core::model::{Game, GameSession};
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::sync::watch;
use spectra_core::rt::time::timeout;

use super::*;
use crate::recorder::RecordJob;
use crate::tools::BoxFuture;

/// A recorder that only notes what it was asked; never a real process.
#[derive(Default)]
struct Log {
    jobs: Mutex<Vec<ReplayJob>>,
    signals: Mutex<Vec<&'static str>>,
    exit: Mutex<Option<watch::Sender<Option<Exit>>>>,
}

struct Fake(Arc<Log>);

struct FakeRun {
    log: Arc<Log>,
    rx: watch::Receiver<Option<Exit>>,
}

impl Recorder for Fake {
    fn name(&self) -> &'static str {
        "fake"
    }
    fn start(&self, _: RecordJob) -> io::Result<Box<dyn Recording>> {
        unreachable!()
    }
    fn adopt(&self, _: u32) -> Option<Box<dyn Recording>> {
        None
    }
    fn start_replay(&self, job: ReplayJob) -> io::Result<Box<dyn Recording>> {
        self.0.jobs.lock().unwrap().push(job);
        let (tx, rx) = watch::channel(None);
        *self.0.exit.lock().unwrap() = Some(tx);
        Ok(Box::new(FakeRun {
            log: self.0.clone(),
            rx,
        }))
    }
}

impl Recording for FakeRun {
    fn pid(&self) -> u32 {
        1
    }
    fn stop(&mut self) -> io::Result<()> {
        self.log.signals.lock().unwrap().push("stop");
        Ok(())
    }
    fn pause(&mut self) -> io::Result<()> {
        Ok(())
    }
    fn kill(&mut self) -> io::Result<()> {
        Ok(())
    }
    fn save(&mut self) -> io::Result<()> {
        self.log.signals.lock().unwrap().push("save");
        Ok(())
    }
    fn wait(&mut self) -> BoxFuture<'_, Exit> {
        Box::pin(async move {
            let got = self
                .rx
                .wait_for(|e| e.is_some())
                .await
                .ok()
                .map(|e| e.clone());
            match got.flatten() {
                Some(e) => e,
                None => std::future::pending().await,
            }
        })
    }
}

fn session() -> Option<GameSession> {
    Some(GameSession {
        class: "steam_app_1".into(),
        pid: 0,
        started: 1,
        away_since: None,
    })
}

fn game(m: &str) -> Option<Game> {
    Some(Game {
        class: "steam_app_1".into(),
        monitor: m.into(),
    })
}

async fn next_info(rx: &mut Receiver<Event>, ok: impl Fn(&ClipsInfo) -> bool) -> ClipsInfo {
    timeout(Duration::from_secs(5), async {
        loop {
            if let Ok(e) = rx.recv().await
                && let Some(i) = e.part::<ClipsInfo>()
                && ok(i)
            {
                return i.clone();
            }
        }
    })
    .await
    .expect("clips info")
}

fn start(enable: bool) -> (Bus, Arc<Log>, tempfile::TempDir) {
    let d = tempfile::tempdir().unwrap();
    let log = Arc::new(Log::default());
    let bus = Bus::new();
    let cfg = Config {
        enable,
        length_s: 30,
        dir: d.path().join("Clips"),
    };
    spectra_core::rt::spawn(run(bus.clone(), cfg, Arc::new(Fake(log.clone()))));
    (bus, log, d)
}

#[spectra_core::rt::test(paused)]
async fn buffer_follows_session_and_saves() {
    let (bus, log, d) = start(true);
    let mut rx = bus.subscribe();
    spectra_core::rt::yield_now().await;
    bus.publish(Event::GameSessionChanged(session()));
    bus.publish(Event::GameChanged(game("DP-1")));
    let i = next_info(&mut rx, |i| i.active).await;
    assert!(i.active && i.enable && i.error.is_none());
    let job = log.jobs.lock().unwrap()[0].clone();
    assert_eq!((job.monitor.as_str(), job.length_s), ("DP-1", 30));
    // Away (game mode off) keeps it; another monitor restarts it.
    bus.publish(Event::GameChanged(None));
    bus.publish(Event::GameChanged(game("DP-2")));
    spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
    assert_eq!(log.jobs.lock().unwrap().len(), 2);
    // Save: the signal, then the newest file in dir is reported.
    bus.publish(Event::Client(ClientMsg::ClipSave));
    spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
    std::fs::write(d.path().join("Clips/Replay_2026.mp4"), b"x").unwrap();
    let i = next_info(&mut rx, |i| i.saved.is_some()).await;
    assert_eq!(i.saved.as_deref(), Some("Replay_2026.mp4"));
    assert_eq!(*log.signals.lock().unwrap(), vec!["stop", "save"]);
    // Session over: stopped.
    bus.publish(Event::GameSessionChanged(None));
    assert!(!next_info(&mut rx, |_| true).await.active);
}

#[spectra_core::rt::test(paused)]
async fn off_by_default_and_a_crash_is_not_restarted() {
    let (bus, log, _d) = start(false);
    bus.publish(Event::GameSessionChanged(session()));
    bus.publish(Event::GameChanged(game("DP-1")));
    spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
    assert!(log.jobs.lock().unwrap().is_empty());

    let (bus, log, _d) = start(true);
    let mut rx = bus.subscribe();
    spectra_core::rt::yield_now().await;
    bus.publish(Event::GameSessionChanged(session()));
    bus.publish(Event::GameChanged(game("DP-1")));
    assert!(next_info(&mut rx, |i| i.active).await.active);
    let tx = log.exit.lock().unwrap().take().unwrap();
    tx.send_replace(Some(Exit {
        success: false,
        detail: "status 1".into(),
    }));
    let i = next_info(&mut rx, |i| i.error.is_some()).await;
    assert!(!i.active && i.error.unwrap().contains("status 1"));
    bus.publish(Event::GameChanged(game("DP-2")));
    spectra_core::rt::time::sleep(Duration::from_millis(10)).await;
    assert_eq!(log.jobs.lock().unwrap().len(), 1);
}

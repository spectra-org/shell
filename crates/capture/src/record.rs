//! Recording. One task owns the state: Idle -> Picking (slurp, Hyprland
//! and `date` in a spawned task, the result on a channel) -> Active -> Stopping
//! -> Idle. Notifications and their action buttons run in spawned tasks that
//! outlive the state.

mod files;
mod notes;
mod start;

use std::future::Future;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::JoinHandle;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::Instant;

pub(crate) use files::file_uri;
use files::{has_content, move_to_final, remove_state, resume, save_state};
use notes::{copy_uri, note_failed, note_stopped};
use start::prepare;

use crate::config::RecordConfig;
use crate::recorder::{Exit, RecordJob, Recorder, Recording};
use crate::screenshot::MonitorsFn;
use crate::tools::{Tools, notify};

/// How long a region pick (or a stuck Hyprland) may hold up the next press.
const PICK_WAIT: Duration = Duration::from_secs(600);
/// How long a recorder gets to finish its file after `stop`.
const STOP_WAIT: Duration = Duration::from_secs(30);
/// How long a killed recorder gets to disappear before it is given up on.
const KILL_WAIT: Duration = Duration::from_secs(5);
/// How long a stop notification waits to learn what it replaces.
const ID_WAIT: Duration = Duration::from_secs(5);
const COPY_WAIT: Duration = Duration::from_secs(30);

const TEMP_PREFIX: &str = ".recording-";
const EXT: &str = "mp4";

/// `$XDG_RUNTIME_DIR/spectra/recording.json`, if the runtime directory is known.
pub fn state_file() -> Option<PathBuf> {
    Some(crate::temp_dir()?.with_file_name("recording.json"))
}

#[derive(Clone, Copy)]
struct Press {
    region: bool,
    sound: bool,
    clipboard: bool,
}

/// The outcome of the spawned part of a start.
enum Picked {
    Job(RecordJob, bool),
    Cancelled,
    /// A body for the failure notification, without the log hint.
    Failed(String),
}

enum Stage {
    Recording,
    /// Stop sent; kill it at this time.
    Stopping(Instant),
    /// Kill sent; give up on it at this time.
    Killed(Instant),
}

struct Active {
    rec: Box<dyn Recording>,
    temp: PathBuf,
    clipboard: bool,
    /// The start notification, which yields its id.
    start_note: Option<JoinHandle<Option<String>>>,
    stage: Stage,
}

enum State {
    Idle,
    Picking,
    Active(Active),
}

impl State {
    fn deadline(&self) -> Option<Instant> {
        match self {
            State::Active(Active {
                stage: Stage::Stopping(at) | Stage::Killed(at),
                ..
            }) => Some(*at),
            _ => None,
        }
    }
}

/// Resolves when the active recorder exits; never otherwise.
async fn exited(state: &mut State) -> Exit {
    match state {
        State::Active(a) => a.rec.wait().await,
        _ => std::future::pending().await,
    }
}

async fn reached(at: Option<Instant>) {
    match at {
        Some(at) => spectra_core::rt::time::sleep_until(at).await,
        None => std::future::pending().await,
    }
}

struct Ctx {
    cfg: RecordConfig,
    recorder: Arc<dyn Recorder>,
    tools: Arc<dyn Tools>,
    state_file: PathBuf,
    monitors: MonitorsFn,
}

/// Subscribes at once (the daemon builds every module future before any
/// runs), then works in the returned future.
pub fn run_record(
    bus: Bus,
    cfg: RecordConfig,
    recorder: Arc<dyn Recorder>,
    tools: Arc<dyn Tools>,
    state_file: PathBuf,
    monitors: MonitorsFn,
) -> impl Future<Output = anyhow::Result<()>> {
    let rx = bus.subscribe();
    let ctx = Arc::new(Ctx {
        cfg,
        recorder,
        tools,
        state_file,
        monitors,
    });
    serve(rx, ctx)
}

async fn serve(mut rx: Receiver<Event>, ctx: Arc<Ctx>) -> anyhow::Result<()> {
    if !ctx.cfg.enable {
        loop {
            if let Err(RecvError::Closed) = rx.recv().await {
                return Ok(());
            }
        }
    }
    let (picked_tx, mut picked_rx) = mpsc::unbounded_channel();
    let mut state = resume(&ctx);
    loop {
        let deadline = state.deadline();
        spectra_core::select! {
            ev = rx.recv() => match ev {
                Ok(Event::Client(ClientMsg::Record { region, sound, clipboard })) => {
                    let press = Press { region, sound, clipboard };
                    on_press(&ctx, &mut state, press, &picked_tx);
                }
                Ok(Event::Client(ClientMsg::RecordPause)) => on_pause(&mut state),
                Ok(_) => {}
                Err(RecvError::Lagged(n)) => eprintln!("record: bus lagged, skipped {n} events"),
                Err(RecvError::Closed) => return Ok(()),
            },
            Some(picked) = picked_rx.recv() => state = on_picked(&ctx, picked),
            exit = exited(&mut state) => end(&ctx, &mut state, exit),
            () = reached(deadline) => on_deadline(&ctx, &mut state),
        }
    }
}

fn on_press(ctx: &Arc<Ctx>, state: &mut State, press: Press, tx: &mpsc::UnboundedSender<Picked>) {
    match state {
        State::Idle => {
            *state = State::Picking;
            let (ctx, tx) = (ctx.clone(), tx.clone());
            spectra_core::rt::spawn(async move {
                let picked =
                    match spectra_core::rt::time::timeout(PICK_WAIT, prepare(&ctx, press)).await {
                        Ok(p) => p,
                        Err(_) => {
                            eprintln!("record: gave up on the start after {PICK_WAIT:?}");
                            Picked::Cancelled
                        }
                    };
                let _ = tx.send(picked);
            });
        }
        State::Active(a) if matches!(a.stage, Stage::Recording) => {
            if let Err(e) = a.rec.stop() {
                eprintln!("record: cannot stop pid {}: {e}", a.rec.pid());
            }
            a.clipboard |= press.clipboard;
            a.stage = Stage::Stopping(Instant::now() + STOP_WAIT);
        }
        // Picking or stopping: extra presses do nothing.
        State::Picking | State::Active(_) => {}
    }
}

fn on_pause(state: &mut State) {
    if let State::Active(a) = state
        && matches!(a.stage, Stage::Recording)
        && let Err(e) = a.rec.pause()
    {
        eprintln!("record: cannot pause pid {}: {e}", a.rec.pid());
    }
}

fn on_deadline(ctx: &Arc<Ctx>, state: &mut State) {
    let State::Active(a) = state else { return };
    match a.stage {
        Stage::Recording => {}
        Stage::Stopping(_) => {
            eprintln!(
                "record: pid {} did not stop within {STOP_WAIT:?}, killing it",
                a.rec.pid()
            );
            if let Err(e) = a.rec.kill() {
                eprintln!("record: cannot kill pid {}: {e}", a.rec.pid());
            }
            a.stage = Stage::Killed(Instant::now() + KILL_WAIT);
        }
        Stage::Killed(_) => {
            eprintln!("record: pid {} survived a kill, giving up", a.rec.pid());
            let exit = Exit {
                success: false,
                detail: "unknown status".into(),
            };
            end(ctx, state, exit);
        }
    }
}

fn on_picked(ctx: &Arc<Ctx>, picked: Picked) -> State {
    match picked {
        Picked::Cancelled => State::Idle,
        Picked::Failed(why) => {
            note_failed(ctx, None, format!("{why} See the daemon log."));
            State::Idle
        }
        Picked::Job(job, clipboard) => {
            let temp = job.output.clone();
            match ctx.recorder.start(job) {
                Ok(rec) => {
                    save_state(ctx, rec.pid(), &temp, clipboard);
                    let c = ctx.clone();
                    let args = ["-p", "Recording started", "Recording..."].map(String::from);
                    let start_note = spectra_core::rt::spawn(async move {
                        let id = notify(c.tools.as_ref(), "record", args.to_vec()).await?;
                        (!id.is_empty() && id.bytes().all(|b| b.is_ascii_digit())).then_some(id)
                    });
                    State::Active(Active {
                        rec,
                        temp,
                        clipboard,
                        start_note: Some(start_note),
                        stage: Stage::Recording,
                    })
                }
                Err(e) => {
                    let name = ctx.recorder.name();
                    eprintln!("record: cannot start {name}: {e}");
                    let _ = std::fs::remove_file(&temp);
                    note_failed(
                        ctx,
                        None,
                        format!("{name} could not start. See the daemon log."),
                    );
                    State::Idle
                }
            }
        }
    }
}

/// The recorder is gone: back to Idle, with its file saved or cleaned up.
fn end(ctx: &Arc<Ctx>, state: &mut State, exit: Exit) {
    let State::Active(a) = std::mem::replace(state, State::Idle) else {
        return;
    };
    let name = ctx.recorder.name();
    if !has_content(&a.temp) {
        eprintln!("record: {name} exited with {} and no file", exit.detail);
        let _ = std::fs::remove_file(&a.temp);
        remove_state(ctx);
        let body = format!("{name} exited with {}. See the daemon log.", exit.detail);
        note_failed(ctx, a.start_note, body);
        return;
    }
    if !exit.success {
        eprintln!(
            "record: {name} exited with {}; keeping the file",
            exit.detail
        );
    }
    let moved = move_to_final(&a.temp);
    remove_state(ctx);
    match moved {
        Ok(path) => {
            if a.clipboard {
                spectra_core::rt::spawn(copy_uri(ctx.clone(), path.clone()));
            }
            spectra_core::rt::spawn(note_stopped(ctx.clone(), path, a.start_note));
        }
        Err(e) => {
            let temp = a.temp.display();
            eprintln!("record: cannot move {temp} to its final name: {e}");
            let body = format!("Cannot rename the file; it stays at {temp}. See the daemon log.");
            note_failed(ctx, a.start_note, body);
        }
    }
}

//! `pairing@1` (197) as a daemon node: Spectra's BlueZ agent pairs one
//! device at a time; its questions are the state's step and an `asked`
//! event, the shell's `answer` goes back to the agent. A failure shows for
//! a few seconds.

use std::sync::Arc;
use std::time::Duration;

use spectra_contracts::pairing::{Command, Current, Ended, State};
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::{Instant, sleep_until};
use spectra_router::{NodeHandle, Out, Outcome};

use crate::port::{Backend, Update};

const ID: &str = "pairing@1";
/// How long a failed pairing stays on screen.
pub const FAILED_FOR: Duration = Duration::from_secs(6);

/// The router's factory for the `pairing` node (nodes/pairing/node.toml).
pub fn factory() -> spectra_router::Factory {
    Arc::new(|h| Box::pin(run(h, Arc::new(crate::system::System::default()))))
}

type Done = (String, Result<(), String>);

struct Pairs {
    backend: Arc<dyn Backend>,
    current: Option<Current>,
    asks: mpsc::UnboundedSender<Update>,
    done: mpsc::UnboundedSender<Done>,
    clear_at: Option<Instant>,
}

pub async fn run(h: NodeHandle, backend: Arc<dyn Backend>) -> anyhow::Result<()> {
    let (asks, mut asked) = mpsc::unbounded_channel();
    let (done, mut ended) = mpsc::unbounded_channel::<Done>();
    let mut p = Pairs {
        backend,
        current: None,
        asks,
        done,
        clear_at: None,
    };
    h.publish(ID, serde_json::to_value(State::default())?);
    loop {
        let before = p.current.clone();
        let clear_at = p.clear_at;
        let clear = async move {
            match clear_at {
                Some(t) => sleep_until(t).await,
                None => std::future::pending().await,
            }
        };
        spectra_core::select! {
            Some(u) = asked.recv() => {
                if let Update::Ask(a) = u
                    && let Some(ev) = super::ask(&mut p.current, a)
                {
                    h.event(ID, "asked", serde_json::to_value(ev)?);
                }
            }
            Some((device, r)) = ended.recv() => {
                if let Err(e) = &r {
                    eprintln!("pairing: failed: {e}");
                }
                let error = r.as_ref().err().map(|e| super::short(e));
                let ours = p.current.as_ref().is_some_and(|c| c.device == device);
                if super::done(&mut p.current, &device, r) {
                    p.clear_at = Some(Instant::now() + FAILED_FOR);
                }
                if ours {
                    h.event(ID, "ended", serde_json::to_value(Ended { device, error })?);
                }
            }
            () = clear => {
                p.clear_at = None;
                p.current = None;
            }
            m = h.next() => match m {
                Some(Out::Command { id, name, args, .. }) => {
                    let outcome = p.command(&name, args);
                    h.reply(id, outcome);
                }
                Some(_) => {}
                None => break,
            },
        }
        if p.current != before {
            let s = State {
                pairing: p.current.clone(),
            };
            h.publish(ID, serde_json::to_value(s)?);
        }
    }
    Ok(())
}

impl Pairs {
    fn command(&mut self, name: &str, args: serde_json::Value) -> Outcome {
        let cmd = serde_json::json!({"name": name, "args": args});
        match serde_json::from_value::<Command>(cmd) {
            Ok(Command::Pair { device }) => self.pair(device),
            Ok(Command::Answer { accept, pin }) => self.answer(accept, pin),
            Err(e) => Outcome::err(format!("{name}: {e}")),
        }
    }

    fn pair(&mut self, device: String) -> Outcome {
        if !device.starts_with("/org/bluez/") {
            return Outcome::err(format!("{device:?} is not a BlueZ device"));
        }
        if !super::start(&mut self.current, &device) {
            return Outcome::err("a pairing runs already");
        }
        self.clear_at = None;
        let job = self.backend.pair(device.clone(), self.asks.clone());
        let done = self.done.clone();
        spectra_core::rt::spawn(async move {
            let r = job.await.map_err(|e| format!("{e:#}"));
            let _ = done.send((device, r));
        });
        Outcome::ok()
    }

    fn answer(&mut self, accept: bool, pin: String) -> Outcome {
        let Some(device) = self.current.as_ref().map(|c| c.device.clone()) else {
            return Outcome::err("no pairing");
        };
        self.backend.answer(accept.then_some(pin));
        if !accept {
            self.current = None;
            let job = self.backend.cancel(device);
            spectra_core::rt::spawn(async move {
                // Already over (declined at the question) is fine.
                let _ = job.await;
            });
        }
        Outcome::ok()
    }
}

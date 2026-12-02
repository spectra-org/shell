//! The engine's task: reads the bus in order, waits for its deadlines and
//! runs each firing's actions in a task of their own. Never returns an
//! error, so it never stops the daemon.

use std::path::PathBuf;
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::mpsc;
use spectra_core::rt::time::Instant;

use crate::compile::Compiled;
use crate::engine::{Engine, Firing, Internal, Out, RollFile};
use crate::model::Action;

/// `rolls`: where the random picks are kept (`<state>/spectra/rules.json`).
pub fn run(
    bus: Bus,
    compiled: Compiled,
    rolls: Option<PathBuf>,
) -> impl std::future::Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let (itx, mut irx) = mpsc::unbounded_channel();
        let saved: RollFile = rolls
            .as_deref()
            .and_then(|p| std::fs::read_to_string(p).ok())
            .and_then(|t| serde_json::from_str(&t).ok())
            .unwrap_or_default();
        let mut e =
            Engine::new(compiled, Box::new(crate::engine::local_now)).with_saved_rolls(saved);
        let out = e.start(Instant::now());
        let exec = |out: Vec<Out>| exec(out, &bus, &itx, rolls.as_deref());
        exec(out);
        loop {
            let deadline = e.next_deadline();
            let out = spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(Event::Client(ClientMsg::RulesExplain)) => {
                        bus.publish(Event::RulesExplained(Arc::new(e.explain())));
                        continue;
                    }
                    Ok(ev) => e.on_event(&ev, Instant::now()),
                    Err(RecvError::Lagged(n)) => {
                        eprintln!("rules: bus lagged, skipped {n} events");
                        continue;
                    }
                    Err(RecvError::Closed) => return Ok(()),
                },
                m = irx.recv() => match m {
                    Some(m) => e.on_internal(m, Instant::now()),
                    None => continue,
                },
                _ = until(deadline) => e.on_tick(Instant::now()),
            };
            exec(out);
        }
    }
}

async fn until(deadline: Option<Instant>) {
    match deadline {
        Some(d) => spectra_core::rt::time::sleep_until(d).await,
        None => std::future::pending().await,
    }
}

fn exec(
    out: Vec<Out>,
    bus: &Bus,
    itx: &mpsc::UnboundedSender<Internal>,
    rolls: Option<&std::path::Path>,
) {
    for o in out {
        match o {
            Out::Publish(e) => bus.publish(e),
            Out::Fire(f) => {
                spectra_core::rt::spawn(actions(f, bus.clone(), itx.clone()));
            }
            Out::SaveRolls(v) => {
                if let Some(p) = rolls
                    && let Err(e) = spectra_core::fsutil::write_atomic(p, &v.to_string())
                {
                    eprintln!("rules: writing {}: {e}", p.display());
                }
            }
        }
    }
}

/// One firing's actions, in order; a failure is reported and the next
/// action runs.
async fn actions(f: Firing, bus: Bus, itx: mpsc::UnboundedSender<Internal>) {
    for a in f.actions {
        let res = match a {
            Action::ModeSet { mode, to } => {
                let _ = itx.send(Internal::ModeSet {
                    mode,
                    to,
                    cause: f.cause.clone(),
                });
                Ok(())
            }
            Action::Notify { title, body } => {
                bus.publish(Event::Notice {
                    summary: title,
                    body: body.unwrap_or_default(),
                });
                Ok(())
            }
            Action::Delay { ms } => {
                spectra_core::rt::time::sleep(Duration::from_millis(ms.into())).await;
                Ok(())
            }
            Action::Feature { kind, params } => {
                bus.publish(Event::Action {
                    kind,
                    params,
                    cause: f.cause.clone(),
                });
                Ok(())
            }
            Action::Run(cmd) => {
                let env = vec![
                    ("SPECTRA_RULE".into(), f.rule.clone()),
                    ("SPECTRA_TRIGGER".into(), f.trigger.clone()),
                    ("SPECTRA_EVENT".into(), f.data.to_string()),
                ];
                let wait = cmd.wait;
                let job = crate::command::run(cmd, env, f.rule.clone());
                if wait {
                    job.await
                } else {
                    let (rule, itx) = (f.rule.clone(), itx.clone());
                    spectra_core::rt::spawn(async move {
                        if let Err(error) = job.await {
                            let _ = itx.send(Internal::Failed { rule, error });
                        }
                    });
                    Ok(())
                }
            }
        };
        if let Err(error) = res {
            let _ = itx.send(Internal::Failed {
                rule: f.rule.clone(),
                error,
            });
        }
    }
}

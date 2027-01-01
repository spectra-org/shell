//! The skeleton of a daemon node: the typed command and, for a node that
//! mirrors a module, the loop that follows the bus, publishes and turns
//! commands into bus events (nodes/README.md, "A daemon node").

use std::sync::Arc;

use serde::de::DeserializeOwned;
use serde_json::Value;
use spectra_core::bus::{Bus, Event};
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::rt::sync::watch;

use crate::{Factory, NodeHandle, Out, Outcome};

/// A command's typed form (`Command` of a contract) from the wire's name
/// and args; the error names the command.
pub fn parse_command<T: DeserializeOwned>(name: &str, args: Value) -> Result<T, String> {
    let cmd = serde_json::json!({"name": name, "args": args});
    serde_json::from_value(cmd).map_err(|e| format!("{name}: {e}"))
}

/// A node that mirrors a module on the bus: the module keeps the state and
/// stays the one writer; the node only shows it and asks it to act.
pub trait Mirror: Default + Send + 'static {
    /// What the node keeps of the module's events.
    type State: Clone + Default + Send + Sync + 'static;

    /// Folds one bus event into the state; `true` when it changed.
    fn follow(state: &mut Self::State, event: &Event) -> bool;

    /// Publishes the state: first, and after every change.
    fn publish(&mut self, h: &NodeHandle, state: &Self::State) -> anyhow::Result<()>;

    /// The module's event for a command to `contract`; an error refuses it.
    fn command(
        &self,
        state: &Self::State,
        contract: &str,
        name: &str,
        args: Value,
    ) -> Result<Event, String>;
}

/// The router's factory for a `Mirror`. Call it before the modules start:
/// the bus does not replay, and the node may be started much later.
pub fn mirror<M: Mirror>(bus: Bus) -> Factory {
    let seen = follow::<M>(&bus);
    Arc::new(move |h| Box::pin(run(M::default(), h, bus.clone(), seen.clone())))
}

/// The module's last state, kept from now on.
fn follow<M: Mirror>(bus: &Bus) -> watch::Receiver<M::State> {
    let mut rx = bus.subscribe();
    let (tx, seen) = watch::channel(M::State::default());
    spectra_core::rt::spawn(async move {
        loop {
            let ev = match rx.recv().await {
                Ok(e) => e,
                Err(RecvError::Lagged(_)) => continue,
                Err(RecvError::Closed) => return,
            };
            tx.send_if_modified(|s| M::follow(s, &ev));
            if tx.is_closed() {
                return;
            }
        }
    });
    seen
}

async fn run<M: Mirror>(
    mut node: M,
    h: NodeHandle,
    bus: Bus,
    mut seen: watch::Receiver<M::State>,
) -> anyhow::Result<()> {
    let state = seen.borrow_and_update().clone();
    node.publish(&h, &state)?;
    let mut following = true;
    loop {
        spectra_core::select! {
            r = seen.changed(), if following => match r {
                Ok(()) => {
                    let state = seen.borrow_and_update().clone();
                    node.publish(&h, &state)?;
                }
                // The daemon is stopping: the last state stays.
                Err(_) => following = false,
            },
            m = h.next() => match m {
                Some(Out::Command { id, contract, name, args, .. }) => {
                    let event = node.command(&seen.borrow(), &contract.to_string(), &name, args);
                    let outcome = match event {
                        Ok(event) => {
                            bus.publish(event);
                            Outcome::ok()
                        }
                        Err(e) => Outcome::err(e),
                    };
                    h.reply(id, outcome);
                }
                Some(_) => {}
                None => return Ok(()),
            },
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[derive(serde::Deserialize, Debug, PartialEq)]
    #[serde(tag = "name", content = "args", rename_all = "snake_case")]
    enum Cmd {
        Set { value: u8 },
    }

    #[test]
    fn a_command_parses_or_names_itself() {
        let ok = parse_command::<Cmd>("set", serde_json::json!({"value": 3}));
        assert_eq!(ok, Ok(Cmd::Set { value: 3 }));
        let bad = parse_command::<Cmd>("set", serde_json::json!({})).unwrap_err();
        assert!(bad.starts_with("set: "), "{bad}");
    }
}

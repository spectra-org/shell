//! Commands down, results up: only to contracts in the sender's `needs`,
//! each answered once (by the provider, or with a timeout).

use std::time::Duration;

use serde_json::{Value, json};
use spectra_core::rt::time::Instant;

use super::state::Hub;
use crate::contract::{ContractId, Kind};
use crate::wire::{Out, Outcome};

pub(crate) struct Pending {
    pub caller: u64,
    pub caller_id: u64,
    pub provider: String,
    pub deadline: Instant,
    pub timeout: Duration,
}

impl Hub {
    #[allow(clippy::too_many_arguments)]
    pub(super) fn command(
        &mut self,
        peer: u64,
        node: &str,
        c: ContractId,
        id: u64,
        name: String,
        args: Value,
        args_held: bool,
        to: Option<String>,
        timeout_ms: Option<u64>,
    ) {
        if !self.owns(peer, node) {
            return;
        }
        let answer = |h: &Hub, e: String| {
            h.send(
                peer,
                Out::Result {
                    id,
                    outcome: Outcome::err(e),
                },
            )
        };
        if !self
            .registry
            .nodes
            .get(node)
            .is_some_and(|m| m.needs.contains(&c))
        {
            return answer(self, format!("{c} is not in {node}'s needs"));
        }
        let Some(spec) = self.specs.get(&c) else {
            return answer(self, format!("{c} is not a known contract"));
        };
        if !spec.commands.contains(&name) {
            return answer(self, format!("{c} has no command {name}"));
        }
        // Held args are not here to check.
        if cfg!(debug_assertions) && !args_held {
            let msg = if args.is_null() {
                json!({"name": name})
            } else {
                json!({"name": name, "args": args})
            };
            if let Err(e) = crate::check::validate(&spec.command, &msg) {
                return answer(self, format!("{c} {name}: {e}"));
            }
        }
        let timeout = timeout_ms.map_or(spec.timeout, Duration::from_millis);
        let provider = match (spec.kind, to) {
            (Kind::Single, _) => self.chosen(&c),
            (Kind::Many, Some(t)) => self
                .registry
                .providers(&c)
                .contains(&t.as_str())
                .then_some(t),
            (Kind::Many, None) => {
                return answer(self, format!("{c} has many providers: name one (to)"));
            }
        };
        let target = provider.as_ref().and_then(|p| {
            self.nodes
                .get(p)
                .and_then(|n| n.peer)
                .map(|peer| (p.clone(), peer))
        });
        let Some((provider, target)) = target else {
            let why = self.view(&c).err().unwrap_or_else(|| "no provider".into());
            return answer(self, format!("{c} is absent: {why}"));
        };
        let local = args_held && target == peer;
        if args_held && !local {
            return self.send(peer, Out::SendArgs { id });
        }
        for s in self
            .subs
            .iter()
            .filter(|s| s.node.is_none() && s.contract == c)
        {
            self.send(
                s.peer,
                Out::Called {
                    contract: c.clone(),
                    name: name.clone(),
                    from: node.into(),
                    to: provider.clone(),
                },
            );
        }
        let rid = self.next_id;
        self.next_id += 1;
        self.pending.insert(
            rid,
            Pending {
                caller: peer,
                caller_id: id,
                provider: provider.clone(),
                deadline: Instant::now() + timeout,
                timeout,
            },
        );
        self.send(
            target,
            Out::Command {
                node: provider,
                contract: c,
                id: rid,
                name,
                args: if local { Value::Null } else { args },
                from: node.into(),
                args_of: local.then_some(id),
            },
        );
    }

    pub(super) fn result(&mut self, peer: u64, node: &str, id: u64, outcome: Outcome) {
        if !self.owns(peer, node) {
            return;
        }
        match self.pending.get(&id) {
            Some(p) if p.provider == node => {}
            // Late (timed out) or not this node's: dropped.
            _ => return,
        }
        let p = self.pending.remove(&id).expect("checked");
        self.send(
            p.caller,
            Out::Result {
                id: p.caller_id,
                outcome,
            },
        );
    }

    pub(super) fn event(
        &mut self,
        peer: u64,
        node: &str,
        c: ContractId,
        name: String,
        data: Value,
    ) {
        if !self.owns(peer, node) {
            return;
        }
        if !self
            .registry
            .nodes
            .get(node)
            .is_some_and(|m| m.provides.contains(&c))
        {
            return self.error(peer, format!("{node} does not provide {c}"));
        }
        if let Some(spec) = self.specs.get(&c) {
            if !spec.events.contains(&name) {
                return self.error(peer, format!("{c} has no event {name}"));
            }
            if cfg!(debug_assertions) {
                let msg = if data.is_null() {
                    json!({"name": name})
                } else {
                    json!({"name": name, "data": data})
                };
                if let Err(e) = crate::check::validate(&spec.event, &msg) {
                    return self.error(peer, format!("{c} event {name}: {e}"));
                }
            }
            if spec.kind == Kind::Single && self.chosen(&c).as_deref() != Some(node) {
                return;
            }
        }
        for s in self.subs.iter().filter(|s| s.contract == c) {
            self.send(
                s.peer,
                Out::Event {
                    node: s.node.clone(),
                    contract: c.clone(),
                    name: name.clone(),
                    data: data.clone(),
                    from: node.into(),
                },
            );
        }
    }

    /// Answers every command past its deadline with a timeout.
    pub(super) fn expire(&mut self, now: Instant) {
        let late: Vec<u64> = self
            .pending
            .iter()
            .filter(|(_, p)| p.deadline <= now)
            .map(|(id, _)| *id)
            .collect();
        for id in late {
            let p = self.pending.remove(&id).expect("listed");
            let e = format!(
                "{} did not answer within {} ms",
                p.provider,
                p.timeout.as_millis()
            );
            self.send(
                p.caller,
                Out::Result {
                    id: p.caller_id,
                    outcome: Outcome::err(e),
                },
            );
        }
    }

    /// The provider left: its open commands fail now, not at their timeout.
    pub(super) fn fail_pending_to(&mut self, node: &str) {
        let gone: Vec<u64> = self
            .pending
            .iter()
            .filter(|(_, p)| p.provider == node)
            .map(|(id, _)| *id)
            .collect();
        for id in gone {
            let p = self.pending.remove(&id).expect("listed");
            self.send(
                p.caller,
                Out::Result {
                    id: p.caller_id,
                    outcome: Outcome::err(format!("{node} stopped")),
                },
            );
        }
    }
}

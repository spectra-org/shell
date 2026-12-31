//! The hub's state and its loop: peers, registered nodes, each provider's
//! last state, subscriptions; what a consumer sees of a contract.

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::sync::Arc;

use serde_json::Value;
use spectra_core::rt::sync::mpsc::UnboundedReceiver;
use spectra_core::rt::time::Instant;

use super::commands::Pending;
use super::life::NodeRt;
use super::{Factory, Req, Router, Setup};
use crate::contract::{ContractId, Spec};
use crate::manifest::{Process, Registry};
use crate::outbox::Outbox;
use crate::plan::spec_map;
use crate::wire::{In, Out};

pub(super) use crate::plan::ROUTER_NODE;

pub(super) struct Peer {
    pub outbox: Arc<Outbox>,
    pub nodes: BTreeSet<String>,
    pub host: Option<Process>,
    /// A daemon node's own link, not a socket.
    pub internal: bool,
}

#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub(super) struct Sub {
    pub contract: ContractId,
    pub peer: u64,
    pub node: Option<String>,
}

pub struct Hub {
    pub(super) router: Router,
    pub(super) specs: BTreeMap<ContractId, Spec>,
    pub(super) registry: Registry,
    pub(super) factories: BTreeMap<String, Factory>,
    pub(super) config: Value,
    pub(super) peers: HashMap<u64, Peer>,
    pub(super) nodes: BTreeMap<String, NodeRt>,
    /// Each provider's last state.
    pub(super) states: BTreeMap<(ContractId, String), Value>,
    pub(super) subs: BTreeSet<Sub>,
    pub(super) pending: HashMap<u64, Pending>,
    pub(super) next_id: u64,
}

impl Hub {
    pub(super) fn new(setup: Setup, router: Router) -> Hub {
        let specs = spec_map(setup.specs);
        let nodes = setup
            .registry
            .nodes
            .keys()
            .map(|n| (n.clone(), NodeRt::default()))
            .collect();
        Hub {
            router,
            specs,
            registry: setup.registry,
            factories: setup.factories,
            config: setup.config,
            peers: HashMap::new(),
            nodes,
            states: BTreeMap::new(),
            subs: BTreeSet::new(),
            pending: HashMap::new(),
            next_id: 1,
        }
    }

    pub(super) async fn run(mut self, mut rx: UnboundedReceiver<Req>) {
        self.publish_config();
        self.publish_views();
        self.apply();
        loop {
            let wake = self.next_wake();
            let req = spectra_core::select! {
                r = rx.recv() => match r {
                    Some(r) => Some(r),
                    None => return,
                },
                () = sleep_until(wake) => None,
            };
            match req {
                Some(r) => self.on(r),
                None => self.on_wake(Instant::now()),
            }
        }
    }

    pub(super) fn on(&mut self, r: Req) {
        match r {
            Req::Join(peer, outbox) => {
                self.peers.insert(
                    peer,
                    Peer {
                        outbox,
                        nodes: BTreeSet::new(),
                        host: None,
                        internal: false,
                    },
                );
            }
            Req::Msg(peer, m) => self.on_msg(peer, m),
            Req::Gone(peer) => self.peer_gone(peer),
            Req::Ended {
                node,
                generation,
                error,
            } => self.ended(&node, generation, error),
            Req::Config(c) => self.reload(c),
        }
    }

    pub(super) fn on_wake(&mut self, now: Instant) {
        self.expire(now);
        self.retry(now);
    }

    fn next_wake(&self) -> Option<Instant> {
        let p = self.pending.values().map(|p| p.deadline);
        let r = self.nodes.values().filter_map(|n| n.retry_at());
        p.chain(r).min()
    }

    fn on_msg(&mut self, peer: u64, m: In) {
        match m {
            // The socket layer acts on it (stops the v1 pushes).
            In::Router => {}
            In::Host { process } => self.host(peer, process),
            In::Register { node } => self.register(peer, &node),
            In::Unregister { node } => {
                if self.owns(peer, &node) {
                    self.node_gone(&node);
                    self.set_stopped(&node);
                }
            }
            In::Subscribe { node, contract } => self.subscribe(peer, node, contract),
            In::Unsubscribe { node, contract } => {
                self.subs.remove(&Sub {
                    contract,
                    peer,
                    node,
                });
            }
            In::Publish {
                node,
                contract,
                patch,
            } => self.publish(peer, &node, contract, &patch),
            In::Command {
                node,
                contract,
                id,
                name,
                args,
                args_held,
                to,
                timeout_ms,
            } => self.command(
                peer, &node, contract, id, name, args, args_held, to, timeout_ms,
            ),
            In::Result { node, id, outcome } => self.result(peer, &node, id, outcome),
            In::Event {
                node,
                contract,
                name,
                data,
            } => self.event(peer, &node, contract, name, data),
            In::Failed { node, error } => {
                if self.owns(peer, &node) {
                    let generation = self.nodes.get(&node).map_or(0, |n| n.generation);
                    self.ended(&node, generation, error);
                }
            }
            In::Graph => {
                let graph = self.graph();
                self.send(peer, Out::Graph { graph });
            }
        }
    }

    pub(super) fn send(&self, peer: u64, out: Out) {
        if let Some(p) = self.peers.get(&peer) {
            p.outbox.push(out);
        }
    }

    pub(super) fn error(&self, peer: u64, message: String) {
        self.send(peer, Out::Error { message });
    }

    /// `node` is registered on `peer`; else tells the peer.
    pub(super) fn owns(&self, peer: u64, node: &str) -> bool {
        let ok = self
            .peers
            .get(&peer)
            .is_some_and(|p| p.nodes.contains(node));
        if !ok {
            self.error(
                peer,
                format!("node {node} is not registered on this connection"),
            );
        }
        ok
    }

    fn peer_gone(&mut self, peer: u64) {
        let Some(p) = self.peers.remove(&peer) else {
            return;
        };
        self.subs.retain(|s| s.peer != peer);
        self.pending.retain(|_, x| x.caller != peer);
        for n in &p.nodes {
            self.node_gone(n);
            // A daemon node's end comes as `Ended`; a qs node waits for its host.
            if !p.internal {
                self.set_stopped(n);
            }
        }
        p.outbox.close();
        self.apply();
    }

    pub(super) fn publish_views(&mut self) {
        let key = (crate::views::views_id(), ROUTER_NODE.to_string());
        self.states.insert(key, crate::views::state(&self.registry));
    }

    pub(super) fn publish_config(&mut self) {
        let c = crate::ContractId::parse("config@1").expect("valid");
        let cfg = self.config.clone();
        let key = (c.clone(), ROUTER_NODE.to_string());
        if self.states.insert(key, cfg).is_some() {
            self.resend(&c);
        }
    }

    fn reload(&mut self, config: Value) {
        self.config = config;
        self.publish_config();
        for n in self.nodes.values_mut() {
            n.clear_failure();
        }
        let ids: Vec<ContractId> = self.specs.keys().cloned().collect();
        for c in ids {
            self.resend(&c);
        }
        self.apply();
    }
}

async fn sleep_until(at: Option<Instant>) {
    match at {
        Some(at) => spectra_core::rt::time::sleep_until(at).await,
        None => std::future::pending().await,
    }
}

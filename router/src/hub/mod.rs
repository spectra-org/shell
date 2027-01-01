//! The router: one task owns every contract's state, the subscriptions,
//! the open commands and the nodes' lifecycle; peers (socket connections
//! and the daemon's own nodes) talk to it through `Conn`.

mod commands;
mod deliver;
mod life;
mod report;
mod spawn;
mod state;

use std::collections::BTreeMap;
use std::future::Future;
use std::sync::Arc;
use std::sync::atomic::{AtomicU64, Ordering};

use serde_json::Value;
use spectra_core::rt::sync::mpsc::{UnboundedSender, unbounded_channel};

use crate::contract::Spec;
use crate::manifest::Registry;
use crate::outbox::Outbox;
use crate::wire::{In, Out};

pub use state::Hub;

/// A daemon node's body: runs until the node stops; an error fails it.
pub type Task = std::pin::Pin<Box<dyn Future<Output = anyhow::Result<()>> + Send>>;
/// Builds a linked-in node (`process = "daemon"`) from its handle.
pub type Factory = Arc<dyn Fn(NodeHandle) -> Task + Send + Sync>;

/// What the router starts with.
#[derive(Default)]
pub struct Setup {
    pub specs: Vec<Spec>,
    pub registry: Registry,
    pub factories: BTreeMap<String, Factory>,
    /// config.toml as JSON.
    pub config: Value,
}

pub(crate) enum Req {
    Join(u64, Arc<Outbox>),
    Msg(u64, In),
    Gone(u64),
    /// A node's task or process ended (`gen`: which start of it).
    Ended {
        node: String,
        generation: u64,
        error: String,
    },
    Config(Value),
}

/// The handle peers use; cheap to clone.
#[derive(Clone)]
pub struct Router {
    tx: UnboundedSender<Req>,
    next: Arc<AtomicU64>,
}

impl Router {
    /// The router and its task (spawn it; it ends when every `Router` and
    /// `Conn` is gone).
    pub fn start(setup: Setup) -> (Router, impl Future<Output = ()> + Send) {
        let (tx, rx) = unbounded_channel();
        let router = Router {
            tx,
            next: Arc::new(AtomicU64::new(1)),
        };
        let hub = Hub::new(setup, router.clone());
        (router, hub.run(rx))
    }

    /// A new peer: a socket connection, `spectra graph`, a test.
    pub fn connect(&self) -> Conn {
        let peer = self.next.fetch_add(1, Ordering::Relaxed);
        let outbox = Arc::new(Outbox::default());
        let _ = self.tx.send(Req::Join(peer, outbox.clone()));
        Conn {
            peer,
            outbox,
            tx: self.tx.clone(),
        }
    }

    /// config.toml changed (a valid one is in use): config@1 republishes,
    /// failed nodes get another start, the graph is computed again.
    pub fn reload(&self, config: Value) {
        let _ = self.tx.send(Req::Config(config));
    }

    pub(crate) fn peer_id(&self) -> u64 {
        self.next.fetch_add(1, Ordering::Relaxed)
    }

    pub(crate) fn sender(&self) -> UnboundedSender<Req> {
        self.tx.clone()
    }
}

/// One peer's link to the router; dropping it unregisters its nodes.
pub struct Conn {
    peer: u64,
    outbox: Arc<Outbox>,
    tx: UnboundedSender<Req>,
}

impl Conn {
    pub fn send(&self, msg: In) {
        let _ = self.tx.send(Req::Msg(self.peer, msg));
    }

    /// The next message for this peer; `None` when the router is gone.
    pub async fn next(&self) -> Option<Out> {
        self.outbox.next().await
    }

    pub fn try_next(&self) -> Option<Out> {
        self.outbox.try_next()
    }
}

impl Drop for Conn {
    fn drop(&mut self) {
        let _ = self.tx.send(Req::Gone(self.peer));
    }
}

/// A daemon node's link: a `Conn` that is already registered as `node`.
pub struct NodeHandle {
    node: String,
    conn: Conn,
}

impl NodeHandle {
    pub fn node(&self) -> &str {
        &self.node
    }

    /// The whole state or a patch of it.
    pub fn publish(&self, contract: &str, patch: Value) {
        if let Ok(c) = crate::ContractId::parse(contract) {
            self.conn.send(In::Publish {
                node: self.node.clone(),
                contract: c,
                patch,
            });
        }
    }

    pub fn subscribe(&self, contract: &str) {
        if let Ok(c) = crate::ContractId::parse(contract) {
            self.conn.send(In::Subscribe {
                node: Some(self.node.clone()),
                contract: c,
            });
        }
    }

    pub fn command(&self, contract: &str, id: u64, name: &str, args: Value) {
        if let Ok(c) = crate::ContractId::parse(contract) {
            self.conn.send(In::Command {
                node: self.node.clone(),
                contract: c,
                id,
                name: name.into(),
                args,
                args_held: false,
                to: None,
                timeout_ms: None,
            });
        }
    }

    pub fn reply(&self, id: u64, outcome: crate::Outcome) {
        self.conn.send(In::Result {
            node: self.node.clone(),
            id,
            outcome,
        });
    }

    pub fn event(&self, contract: &str, name: &str, data: Value) {
        if let Ok(c) = crate::ContractId::parse(contract) {
            self.conn.send(In::Event {
                node: self.node.clone(),
                contract: c,
                name: name.into(),
                data,
            });
        }
    }

    pub async fn next(&self) -> Option<Out> {
        self.conn.next().await
    }
}

#[cfg(test)]
mod tests;

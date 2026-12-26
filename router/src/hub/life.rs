//! Lifecycle: the wanted nodes are the `always` ones and, transitively,
//! the providers of what they need; those run, the rest stop. A failure
//! follows the node's `restart`; `failed` lasts until a config reload.

use std::collections::BTreeSet;
use std::time::Duration;

use spectra_core::rt::JoinHandle;
use spectra_core::rt::time::Instant;

use super::state::{Hub, Peer, ROUTER_NODE};
use super::{NodeHandle, Req};
use crate::contract::Kind;
use crate::manifest::{Manifest, Process, Restart};
use crate::outbox::Outbox;
use crate::wire::Out;

#[derive(Debug, Default, PartialEq)]
pub(crate) enum Status {
    #[default]
    Stopped,
    /// Asked to start (a qs host told, a process spawned), not registered yet.
    Starting,
    Running,
    Failed(String),
    Retry(Instant, String),
}

#[derive(Default)]
pub(crate) struct NodeRt {
    pub status: Status,
    pub peer: Option<u64>,
    pub task: Option<JoinHandle<()>>,
    /// Counts the starts, so a stale `Ended` is ignored.
    pub generation: u64,
    pub restarts: u32,
}

/// A node's task (and an own node's process, `kill_on_drop`) ends with the router.
impl Drop for NodeRt {
    fn drop(&mut self) {
        self.stop_task();
    }
}

impl NodeRt {
    pub fn retry_at(&self) -> Option<Instant> {
        match self.status {
            Status::Retry(at, _) => Some(at),
            _ => None,
        }
    }

    pub fn why_absent(&self, name: &str) -> String {
        match &self.status {
            Status::Failed(e) => format!("{name} failed: {e}"),
            Status::Retry(_, e) => format!("{name} failed, retrying: {e}"),
            Status::Stopped => format!("{name} is not running"),
            Status::Starting => format!("{name} is starting"),
            Status::Running => format!("{name} has not published yet"),
        }
    }

    pub fn clear_failure(&mut self) {
        if matches!(self.status, Status::Failed(_) | Status::Retry(..)) {
            self.status = Status::Stopped;
        }
        self.restarts = 0;
    }

    fn stop_task(&mut self) {
        if let Some(t) = self.task.take() {
            t.abort();
        }
    }
}

/// The wait before the n-th backoff restart: 1, 2, 4 … 60 s.
pub fn backoff(n: u32) -> Duration {
    Duration::from_secs((1u64 << n.min(6)).min(60))
}

impl Hub {
    /// The `always` nodes and every provider they (transitively) need.
    pub(super) fn wanted(&self) -> BTreeSet<String> {
        let mut want: BTreeSet<String> = BTreeSet::new();
        let mut todo: Vec<String> = self
            .registry
            .nodes
            .values()
            .filter(|m| m.always)
            .map(|m| m.name.clone())
            .collect();
        while let Some(n) = todo.pop() {
            if !want.insert(n.clone()) {
                continue;
            }
            let Some(m) = self.registry.nodes.get(&n) else {
                continue;
            };
            for c in &m.needs {
                let providers: Vec<String> = match self.kind(c) {
                    Kind::Single => self.chosen(c).into_iter().collect(),
                    Kind::Many => self
                        .registry
                        .providers(c)
                        .iter()
                        .map(|p| p.to_string())
                        .collect(),
                };
                todo.extend(providers.into_iter().filter(|p| p != ROUTER_NODE));
            }
        }
        want
    }

    /// Starts what is wanted and stops the rest.
    pub(super) fn apply(&mut self) {
        let want = self.wanted();
        let names: Vec<String> = self.registry.nodes.keys().cloned().collect();
        for n in names {
            let on = want.contains(&n);
            let st = &self.nodes[&n].status;
            let idle = matches!(st, Status::Stopped);
            let active = matches!(st, Status::Starting | Status::Running);
            if on && idle {
                self.start(&n);
            } else if !on && (active || self.nodes[&n].retry_at().is_some()) {
                self.stop(&n);
            }
        }
    }

    fn start(&mut self, name: &str) {
        let m = self.registry.nodes[name].clone();
        let generation = {
            let n = self.nodes.get_mut(name).expect("registered");
            n.generation += 1;
            n.generation
        };
        match m.process {
            Process::Daemon => self.start_daemon(&m, generation),
            Process::Own => self.start_own(&m, generation),
            Process::Qs => {
                let host = self
                    .peers
                    .iter()
                    .find(|(_, p)| p.host == Some(Process::Qs))
                    .map(|(id, _)| *id);
                let Some(host) = host else { return };
                self.nodes.get_mut(name).expect("registered").status = Status::Starting;
                self.send(
                    host,
                    Out::Start {
                        node: name.into(),
                        path: m.qml_path(),
                    },
                );
            }
        }
    }

    fn start_daemon(&mut self, m: &Manifest, generation: u64) {
        let Some(factory) = self.factories.get(&m.name).cloned() else {
            let n = self.nodes.get_mut(&m.name).expect("registered");
            n.status = Status::Failed("not linked into this daemon".into());
            return;
        };
        let peer = self.router.peer_id();
        let outbox = std::sync::Arc::new(Outbox::default());
        self.peers.insert(
            peer,
            Peer {
                outbox: outbox.clone(),
                nodes: BTreeSet::from([m.name.clone()]),
                host: None,
                internal: true,
            },
        );
        let tx = self.router.sender();
        let handle = NodeHandle {
            node: m.name.clone(),
            conn: super::Conn {
                peer,
                outbox,
                tx: tx.clone(),
            },
        };
        let body = factory(handle);
        let node = m.name.clone();
        let task = spectra_core::rt::spawn(async move {
            let error = match body.await {
                Ok(()) => "ended".to_string(),
                Err(e) => format!("{e:#}"),
            };
            let _ = tx.send(Req::Ended {
                node,
                generation,
                error,
            });
        });
        let n = self.nodes.get_mut(&m.name).expect("registered");
        n.status = Status::Running;
        n.peer = Some(peer);
        n.task = Some(task);
    }

    fn start_own(&mut self, m: &Manifest, generation: u64) {
        let prog = &m.exec[0];
        let prog = if prog.contains('/') && !prog.starts_with('/') {
            m.dir.join(prog)
        } else {
            prog.into()
        };
        let mut cmd = spectra_core::rt::process::Command::new(prog);
        cmd.args(&m.exec[1..])
            .env("SPECTRA_NODE", &m.name)
            .current_dir(&m.dir)
            .kill_on_drop(true);
        let tx = self.router.sender();
        let node = m.name.clone();
        let task = spectra_core::rt::spawn(async move {
            let error = match cmd.status().await {
                Ok(s) => format!("exited ({s})"),
                Err(e) => format!("could not start: {e}"),
            };
            let _ = tx.send(Req::Ended {
                node,
                generation,
                error,
            });
        });
        let n = self.nodes.get_mut(&m.name).expect("registered");
        n.status = Status::Starting;
        n.task = Some(task);
    }

    fn stop(&mut self, name: &str) {
        let m = self.registry.nodes[name].clone();
        if m.process == Process::Qs
            && let Some(host) = self
                .peers
                .iter()
                .find(|(_, p)| p.host == Some(Process::Qs))
                .map(|(id, _)| *id)
        {
            self.send(host, Out::Stop { node: name.into() });
        }
        if let Some(peer) = self.nodes[name].peer
            && self.peers.get(&peer).is_some_and(|p| p.internal)
            && let Some(p) = self.peers.remove(&peer)
        {
            p.outbox.close();
        }
        self.node_gone(name);
        let n = self.nodes.get_mut(name).expect("registered");
        n.stop_task();
        n.status = Status::Stopped;
    }

    pub(super) fn set_stopped(&mut self, name: &str) {
        if let Some(n) = self.nodes.get_mut(name)
            && matches!(n.status, Status::Running | Status::Starting)
        {
            n.status = Status::Stopped;
        }
    }

    pub(super) fn host(&mut self, peer: u64, process: Process) {
        if let Some(p) = self.peers.get_mut(&peer) {
            p.host = Some(process);
        }
        // Nodes told to start by an earlier host start again here.
        for n in self.nodes.values_mut() {
            if n.status == Status::Starting && n.peer.is_none() {
                n.status = Status::Stopped;
            }
        }
        self.apply();
    }

    pub(super) fn register(&mut self, peer: u64, name: &str) {
        let Some(m) = self.registry.nodes.get(name) else {
            return self.error(peer, format!("no node.toml for node {name}"));
        };
        if m.process == Process::Daemon {
            return self.error(peer, format!("{name} is a daemon node"));
        }
        if self.nodes[name].peer.is_some() {
            return self.error(peer, format!("{name} is already registered"));
        }
        let Some(p) = self.peers.get_mut(&peer) else {
            return;
        };
        p.nodes.insert(name.into());
        let n = self.nodes.get_mut(name).expect("registered");
        n.peer = Some(peer);
        n.status = Status::Running;
        self.send(peer, Out::Registered { node: name.into() });
    }

    /// A node's task or process ended, or a QML node reported a failure.
    pub(super) fn ended(&mut self, name: &str, generation: u64, error: String) {
        let Some(n) = self.nodes.get(name) else {
            return;
        };
        if n.generation != generation || n.status == Status::Stopped {
            return;
        }
        let peer = n.peer;
        if let Some(peer) = peer
            && self.peers.get(&peer).is_some_and(|p| p.internal)
            && let Some(p) = self.peers.remove(&peer)
        {
            p.outbox.close();
        }
        self.node_gone(name);
        eprintln!("spectra: router: node {name} failed: {error}");
        let restart = self.registry.nodes[name].restart;
        let n = self.nodes.get_mut(name).expect("registered");
        n.task = None;
        match restart {
            Restart::Once if n.restarts == 0 => {
                n.restarts += 1;
                n.status = Status::Stopped;
                self.apply();
            }
            Restart::Backoff => {
                n.status = Status::Retry(Instant::now() + backoff(n.restarts), error);
                n.restarts += 1;
            }
            _ => n.status = Status::Failed(error),
        }
    }

    pub(super) fn retry(&mut self, now: Instant) {
        let due: Vec<String> = self
            .nodes
            .iter()
            .filter(|(_, n)| n.retry_at().is_some_and(|at| at <= now))
            .map(|(k, _)| k.clone())
            .collect();
        for k in due {
            self.nodes.get_mut(&k).expect("listed").status = Status::Stopped;
        }
        self.apply();
    }
}

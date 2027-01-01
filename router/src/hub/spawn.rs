//! Starting a node's body: a daemon node's task on its factory, an own
//! node's process (`exec`). Either reports `Req::Ended` when it stops.

use std::collections::BTreeSet;

use super::life::Status;
use super::state::{Hub, Peer};
use super::{NodeHandle, Req};
use crate::manifest::Manifest;
use crate::outbox::Outbox;

impl Hub {
    pub(super) fn start_daemon(&mut self, m: &Manifest, generation: u64) {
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

    pub(super) fn start_own(&mut self, m: &Manifest, generation: u64) {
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
}

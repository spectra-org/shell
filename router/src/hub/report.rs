//! The graph as `spectra graph` shows it.

use std::collections::BTreeSet;

use super::life::Status;
use super::state::{Hub, ROUTER_NODE};
use crate::contract::Kind;
use crate::graph::{AbsentView, ContractView, Graph, NodeView};

impl Hub {
    pub(super) fn graph(&self) -> Graph {
        let want = self.wanted();
        let nodes = self
            .registry
            .nodes
            .values()
            .map(|m| {
                let n = &self.nodes[&m.name];
                let (status, error) = match &n.status {
                    Status::Stopped => ("stopped", None),
                    Status::Starting => ("starting", None),
                    Status::Running => ("running", None),
                    Status::Failed(e) => ("failed", Some(e.clone())),
                    Status::Retry(_, e) => ("retrying", Some(e.clone())),
                };
                NodeView {
                    name: m.name.clone(),
                    process: m.process,
                    provides: m.provides.iter().map(|c| c.to_string()).collect(),
                    needs: m.needs.iter().map(|c| c.to_string()).collect(),
                    always: m.always,
                    restart: m.restart,
                    wanted: want.contains(&m.name),
                    status: status.into(),
                    error,
                    dir: m.dir.display().to_string(),
                }
            })
            .collect();
        let mut ids: BTreeSet<_> = self.specs.keys().cloned().collect();
        for m in self.registry.nodes.values() {
            ids.extend(m.provides.iter().chain(&m.needs).cloned());
        }
        let contracts = ids
            .iter()
            .map(|c| {
                let mut providers: Vec<String> = self
                    .registry
                    .providers(c)
                    .iter()
                    .map(|p| p.to_string())
                    .collect();
                if c.to_string() == "config@1" {
                    providers.push(ROUTER_NODE.into());
                }
                let kind = self.specs.get(c).map(|s| s.kind);
                ContractView {
                    id: c.to_string(),
                    kind,
                    providers,
                    chosen: (kind != Some(Kind::Many)).then(|| self.chosen(c)).flatten(),
                    consumers: self
                        .registry
                        .nodes
                        .values()
                        .filter(|m| m.needs.contains(c))
                        .map(|m| m.name.clone())
                        .collect(),
                    live: self.view(c).is_ok(),
                }
            })
            .collect();
        let mut absent = Vec::new();
        for m in self
            .registry
            .nodes
            .values()
            .filter(|m| want.contains(&m.name))
        {
            for c in &m.needs {
                if let Err(reason) = self.view(c) {
                    absent.push(AbsentView {
                        node: m.name.clone(),
                        contract: c.to_string(),
                        reason,
                    });
                }
            }
        }
        Graph {
            nodes,
            contracts,
            absent,
            errors: self.registry.errors.clone(),
        }
    }
}

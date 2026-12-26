//! The graph as `spectra graph` shows it: the plan plus what is running.

use super::life::Status;
use super::state::Hub;
use crate::contract::ContractId;
use crate::graph::{AbsentView, Graph};

impl Hub {
    pub(super) fn graph(&self) -> Graph {
        let mut g = self.plan().graph();
        for view in &mut g.nodes {
            let (status, error) = match &self.nodes[&view.name].status {
                Status::Stopped => ("stopped", None),
                Status::Starting => ("starting", None),
                Status::Running => ("running", None),
                Status::Failed(e) => ("failed", Some(e.clone())),
                Status::Retry(_, e) => ("retrying", Some(e.clone())),
            };
            view.status = status.into();
            view.error = error;
        }
        for c in &mut g.contracts {
            c.live = ContractId::parse(&c.id).is_ok_and(|id| self.view(&id).is_ok());
        }
        g.absent = self
            .registry
            .nodes
            .values()
            .filter(|m| g.nodes.iter().any(|n| n.name == m.name && n.wanted))
            .flat_map(|m| m.needs.iter().map(move |c| (m, c)))
            .filter_map(|(m, c)| {
                let reason = self.view(c).err()?;
                Some(AbsentView {
                    node: m.name.clone(),
                    contract: c.to_string(),
                    reason,
                })
            })
            .collect();
        g
    }
}

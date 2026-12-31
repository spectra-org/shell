//! What `spectra graph` shows: the nodes, the contracts with their
//! providers and consumers, and every need nobody serves now.

use std::fmt::Write;

use serde::{Deserialize, Serialize};

use crate::contract::Kind;
use crate::manifest::{Process, Restart};

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Graph {
    pub nodes: Vec<NodeView>,
    pub contracts: Vec<ContractView>,
    /// `node needs contract`, with why nobody serves it.
    pub absent: Vec<AbsentView>,
    /// node.toml files that did not load.
    pub errors: Vec<String>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct NodeView {
    pub name: String,
    pub process: Process,
    pub provides: Vec<String>,
    pub needs: Vec<String>,
    pub always: bool,
    pub restart: Restart,
    /// Something needs it (or `always`).
    pub wanted: bool,
    /// `running`, `starting`, `stopped`, `failed`, `retrying`.
    pub status: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
    pub dir: String,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ContractView {
    pub id: String,
    /// `None`: no schema is known (only node.toml files name it).
    pub kind: Option<Kind>,
    pub providers: Vec<String>,
    /// `single`: the provider in use.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub chosen: Option<String>,
    pub consumers: Vec<String>,
    /// A provider has published a state.
    pub live: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct AbsentView {
    pub node: String,
    pub contract: String,
    pub reason: String,
}

impl Graph {
    /// The human form of `spectra graph`.
    pub fn text(&self) -> String {
        let mut s = String::from("nodes:\n");
        for n in &self.nodes {
            let err = n
                .error
                .as_deref()
                .map(|e| format!(" ({e})"))
                .unwrap_or_default();
            let want = if n.wanted { "" } else { ", unused" };
            let _ = writeln!(
                s,
                "  {:<14} {:<7} {}{want}{err}",
                n.name,
                proc_name(n.process),
                n.status
            );
            if !n.provides.is_empty() {
                let _ = writeln!(s, "    provides {}", n.provides.join(", "));
            }
            if !n.needs.is_empty() {
                let _ = writeln!(s, "    needs    {}", n.needs.join(", "));
            }
        }
        s.push_str("contracts:\n");
        for c in &self.contracts {
            let kind = match c.kind {
                Some(Kind::Single) => "single",
                Some(Kind::Many) => "many",
                None => "unknown",
            };
            let chosen = c
                .chosen
                .as_deref()
                .map(|p| format!(" → {p}"))
                .unwrap_or_default();
            let live = if c.live { "live" } else { "absent" };
            let _ = writeln!(
                s,
                "  {:<14} {kind:<7} {live:<6} providers [{}]{chosen}, consumers [{}]",
                c.id,
                c.providers.join(", "),
                c.consumers.join(", ")
            );
        }
        if !self.absent.is_empty() {
            s.push_str("absent:\n");
            for a in &self.absent {
                let _ = writeln!(s, "  {} needs {}: {}", a.node, a.contract, a.reason);
            }
        }
        for e in &self.errors {
            let _ = writeln!(s, "error: {e}");
        }
        s
    }
}

fn proc_name(p: Process) -> &'static str {
    match p {
        Process::Daemon => "daemon",
        Process::Own => "own",
        Process::Qs => "qs",
        Process::None => "none",
    }
}

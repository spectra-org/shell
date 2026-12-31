//! The graph as node.toml files and contracts describe it, without a running
//! router: who provides what, which nodes are wanted, what is wrong with it.
//! The hub uses the same rules and adds what is running.

use std::collections::{BTreeMap, BTreeSet};

use serde_json::Value;

use crate::contract::{ContractId, Kind, Spec, config_spec};
use crate::graph::{AbsentView, ContractView, Graph, NodeView};
use crate::manifest::{Process, Registry};

/// The provider name config@1 is served under.
pub const ROUTER_NODE: &str = "router";

/// The router's own contracts: config@1 and views@1.
pub fn is_own(c: &ContractId) -> bool {
    *c == config_spec().id || *c == crate::views::views_id()
}

/// Every known contract, config@1 included.
pub(crate) fn spec_map(specs: Vec<Spec>) -> BTreeMap<ContractId, Spec> {
    let mut map: BTreeMap<_, _> = specs.into_iter().map(|s| (s.id.clone(), s)).collect();
    for own in [config_spec(), crate::views::views_spec()] {
        map.insert(own.id.clone(), own);
    }
    map
}

pub(crate) struct Plan<'a> {
    pub registry: &'a Registry,
    pub specs: &'a BTreeMap<ContractId, Spec>,
    /// config.toml as JSON (`[router] providers`).
    pub config: &'a Value,
}

impl Plan<'_> {
    pub fn kind(&self, c: &ContractId) -> Kind {
        self.specs.get(c).map_or(Kind::Single, |s| s.kind)
    }

    /// The provider a `single` contract uses: the one `[router] providers`
    /// picks, else the first by name.
    pub fn chosen(&self, c: &ContractId) -> Option<String> {
        if is_own(c) {
            return Some(ROUTER_NODE.into());
        }
        let all = self.registry.providers(c);
        match self.config["router"]["providers"][c.to_string()].as_str() {
            Some(p) => all.contains(&p).then(|| p.to_string()),
            None => all.first().map(|p| p.to_string()),
        }
    }

    fn providers_in_use(&self, c: &ContractId) -> Vec<String> {
        match self.kind(c) {
            Kind::Single => self.chosen(c).into_iter().collect(),
            Kind::Many => self
                .registry
                .providers(c)
                .iter()
                .map(|p| p.to_string())
                .collect(),
        }
    }

    /// The `always` nodes and every provider they (transitively) need.
    pub fn wanted(&self) -> BTreeSet<String> {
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
                let providers = self.providers_in_use(c);
                todo.extend(providers.into_iter().filter(|p| p != ROUTER_NODE));
            }
        }
        want
    }

    /// The report with every node stopped and nothing live.
    pub fn graph(&self) -> Graph {
        let want = self.wanted();
        let nodes = self
            .registry
            .nodes
            .values()
            .map(|m| NodeView {
                name: m.name.clone(),
                process: m.process,
                provides: m.provides.iter().map(|c| c.to_string()).collect(),
                needs: m.needs.iter().map(|c| c.to_string()).collect(),
                always: m.always,
                restart: m.restart,
                wanted: want.contains(&m.name),
                status: "stopped".into(),
                error: None,
                dir: m.dir.display().to_string(),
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
                if is_own(c) {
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
                    live: false,
                }
            })
            .collect();
        let absent = self
            .registry
            .nodes
            .values()
            .flat_map(|m| m.needs.iter().map(move |c| (m, c)))
            .filter(|(_, c)| self.providers_in_use(c).is_empty())
            .map(|(m, c)| AbsentView {
                node: m.name.clone(),
                contract: c.to_string(),
                reason: "no provider is installed".into(),
            })
            .collect();
        Graph {
            nodes,
            contracts,
            absent,
            errors: self.registry.errors.clone(),
        }
    }

    /// A chain of nodes that need each other, if any. A node needing its own
    /// contract (two halves of one node) is not one.
    fn cycle(&self) -> Option<Vec<String>> {
        let mut done = BTreeSet::new();
        let mut path = Vec::new();
        self.registry
            .nodes
            .keys()
            .find_map(|n| self.walk(n, &mut path, &mut done))
    }

    fn walk(
        &self,
        node: &str,
        path: &mut Vec<String>,
        done: &mut BTreeSet<String>,
    ) -> Option<Vec<String>> {
        if let Some(at) = path.iter().position(|p| p == node) {
            let mut cycle = path[at..].to_vec();
            cycle.push(node.into());
            return Some(cycle);
        }
        if done.contains(node) {
            return None;
        }
        let m = self.registry.nodes.get(node)?;
        path.push(node.into());
        let found = m
            .needs
            .iter()
            .flat_map(|c| self.registry.providers(c))
            .filter(|p| *p != node)
            .find_map(|p| self.walk(p, path, done));
        path.pop();
        done.insert(node.into());
        found
    }
}

/// The static graph of `registry` with the default providers.
pub fn graph(registry: &Registry, specs: Vec<Spec>) -> Graph {
    let specs = spec_map(specs);
    Plan {
        registry,
        specs: &specs,
        config: &Value::Null,
    }
    .graph()
}

/// What the graph check refuses: node.toml files that do not load, unknown
/// contracts, needs nobody provides, cycles, and daemon nodes that are not
/// among `linked`. Empty: the graph is sound.
pub fn problems(registry: &Registry, specs: Vec<Spec>, linked: &[String]) -> Vec<String> {
    let specs = spec_map(specs);
    let plan = Plan {
        registry,
        specs: &specs,
        config: &Value::Null,
    };
    let mut out = registry.errors.clone();
    out.extend(crate::views::problems(registry));
    for m in registry.nodes.values() {
        for c in m.provides.iter().chain(&m.needs) {
            if !specs.contains_key(c) {
                out.push(format!("{}: unknown contract {c}", m.name));
            }
        }
        for c in &m.needs {
            if plan.providers_in_use(c).is_empty() {
                out.push(format!("{}: nobody provides {c}", m.name));
            }
        }
        if m.process == Process::Daemon && !linked.contains(&m.name) {
            out.push(format!("{}: a daemon node no factory links", m.name));
        }
    }
    if let Some(c) = plan.cycle() {
        out.push(format!("cycle: {}", c.join(" → ")));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::manifest::Manifest;
    use std::path::Path;

    fn registry(nodes: &[&str]) -> Registry {
        let mut r = Registry::default();
        for text in nodes {
            let m = Manifest::parse(text, Path::new("/n")).unwrap();
            r.nodes.insert(m.name.clone(), m);
        }
        r
    }

    fn node(name: &str, provides: &str, needs: &str) -> String {
        format!("name = \"{name}\"\nprovides = [{provides}]\nneeds = [{needs}]\nprocess = \"qs\"\n")
    }

    fn spec(id: &str) -> Spec {
        Spec {
            id: ContractId::parse(id).unwrap(),
            ..config_spec()
        }
    }

    fn check(nodes: &[String], linked: &[String]) -> Vec<String> {
        let r = registry(&nodes.iter().map(String::as_str).collect::<Vec<_>>());
        problems(&r, vec![spec("a@1"), spec("b@1")], linked)
    }

    #[test]
    fn a_sound_graph_has_no_problems() {
        let nodes = [
            node("top", "", "\"a@1\", \"config@1\""),
            node("low", "\"a@1\"", "\"a@1\""),
        ];
        assert_eq!(check(&nodes, &[]), Vec::<String>::new());
    }

    #[test]
    fn finds_cycles_unknown_contracts_and_missing_providers() {
        let cycle = [
            node("one", "\"a@1\"", "\"b@1\""),
            node("two", "\"b@1\"", "\"a@1\""),
        ];
        assert_eq!(check(&cycle, &[]), ["cycle: one → two → one"]);
        let bad = [node("top", "", "\"c@1\"")];
        assert_eq!(
            check(&bad, &[]),
            ["top: unknown contract c@1", "top: nobody provides c@1"]
        );
    }

    #[test]
    fn a_daemon_node_must_be_linked() {
        let nodes = [node("d", "\"a@1\"", "").replace("\"qs\"", "\"daemon\"")];
        assert_eq!(check(&nodes, &[]), ["d: a daemon node no factory links"]);
        assert!(check(&nodes, &["d".into()]).is_empty());
    }
}

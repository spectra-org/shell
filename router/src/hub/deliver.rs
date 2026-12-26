//! What consumers see of a contract and how a change reaches them:
//! snapshots, patches, absent; `single` picks, `many` collects, config@1
//! is scoped to each node.

use serde_json::{Map, Value};

use super::state::{Hub, ROUTER_NODE, Sub};
use crate::contract::{ContractId, Kind};
use crate::patch;
use crate::wire::Out;

impl Hub {
    pub(super) fn kind(&self, c: &ContractId) -> Kind {
        self.specs.get(c).map_or(Kind::Single, |s| s.kind)
    }

    /// The provider a `single` contract uses: the one `[router] providers`
    /// picks, else the first by name.
    pub(super) fn chosen(&self, c: &ContractId) -> Option<String> {
        if c.name() == "config" && c.major() == 1 {
            return Some(ROUTER_NODE.into());
        }
        let all = self.registry.providers(c);
        let pick = self.config["router"]["providers"][c.to_string()].as_str();
        match pick {
            Some(p) => all.contains(&p).then(|| p.to_string()),
            None => all.first().map(|p| p.to_string()),
        }
    }

    /// What a consumer of `c` sees, or why it is absent.
    pub(super) fn view(&self, c: &ContractId) -> Result<Value, String> {
        match self.kind(c) {
            Kind::Single => {
                let Some(p) = self.chosen(c) else {
                    return Err(
                        match self.config["router"]["providers"][c.to_string()].as_str() {
                            Some(p) => format!("the picked provider {p} is not installed"),
                            None => "no provider is installed".into(),
                        },
                    );
                };
                self.states
                    .get(&(c.clone(), p.clone()))
                    .cloned()
                    .ok_or_else(|| self.why_not(&p))
            }
            Kind::Many => {
                let all: Map<String, Value> = self
                    .states
                    .iter()
                    .filter(|((sc, _), _)| sc == c)
                    .map(|((_, p), s)| (p.clone(), s.clone()))
                    .collect();
                if all.is_empty() {
                    Err("no provider is running".into())
                } else {
                    Ok(Value::Object(all))
                }
            }
        }
    }

    pub(super) fn why_not(&self, p: &str) -> String {
        match self.nodes.get(p) {
            Some(n) => n.why_absent(p),
            None => format!("{p} has not published yet"),
        }
    }

    /// `state` as `sub` sees it (config@1: its own section).
    pub(super) fn scoped(&self, sub: &Sub, state: &Value) -> Option<Value> {
        let scoped = self.specs.get(&sub.contract).is_some_and(|s| s.scoped);
        match (&sub.node, scoped) {
            (Some(n), true) => Some(state.get(n).cloned().unwrap_or(Value::Object(Map::new()))),
            _ => Some(state.clone()),
        }
    }

    pub(super) fn subscribe(&mut self, peer: u64, node: Option<String>, contract: ContractId) {
        if let Some(n) = &node
            && !self.owns(peer, n)
        {
            return;
        }
        let sub = Sub {
            contract,
            peer,
            node,
        };
        self.snapshot_to(&sub);
        self.subs.insert(sub);
    }

    pub(super) fn snapshot_to(&self, sub: &Sub) {
        let out = match self.view(&sub.contract) {
            Ok(s) => Out::Snapshot {
                node: sub.node.clone(),
                contract: sub.contract.clone(),
                state: self.scoped(sub, &s).unwrap_or_default(),
            },
            Err(reason) => Out::Absent {
                node: sub.node.clone(),
                contract: sub.contract.clone(),
                reason,
            },
        };
        self.send(sub.peer, out);
    }

    /// Every subscriber of `c` gets the snapshot (or absent) again.
    pub(super) fn resend(&self, c: &ContractId) {
        for s in self.subs.iter().filter(|s| &s.contract == c) {
            self.snapshot_to(s);
        }
    }

    pub(super) fn fan_patch(&self, c: &ContractId, visible: &Value) {
        for s in self.subs.iter().filter(|s| &s.contract == c) {
            let scoped = self.specs.get(c).is_some_and(|sp| sp.scoped);
            let p = match (&s.node, scoped) {
                (Some(n), true) => match visible.get(n) {
                    Some(p) => p.clone(),
                    None => continue,
                },
                _ => visible.clone(),
            };
            self.send(
                s.peer,
                Out::Patch {
                    node: s.node.clone(),
                    contract: c.clone(),
                    patch: p,
                },
            );
        }
    }

    pub(super) fn publish(&mut self, peer: u64, node: &str, c: ContractId, p: &Value) {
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
        self.set_state(&c, node, p, Some(peer));
    }

    /// Applies a provider's patch and tells the consumers what changed.
    pub(super) fn set_state(&mut self, c: &ContractId, node: &str, p: &Value, peer: Option<u64>) {
        let key = (c.clone(), node.to_string());
        let old = self.states.get(&key).cloned();
        let mut new = old.clone().unwrap_or(Value::Object(Map::new()));
        patch::merge(&mut new, p);
        if cfg!(debug_assertions)
            && let Some(spec) = self.specs.get(c)
            && let Err(e) = crate::check::validate(&spec.state, &new)
        {
            if let Some(peer) = peer {
                self.error(peer, format!("{c} state from {node} rejected: {e}"));
            }
            eprintln!("spectra: router: {c} state from {node} rejected: {e}");
            return;
        }
        let was_absent = self.view(c).is_err();
        self.states.insert(key, new.clone());
        let visible = self.view(c).is_ok_and(|_| self.is_visible(c, node));
        if !visible {
            return;
        }
        if was_absent || old.is_none() && self.kind(c) == Kind::Single {
            return self.resend(c);
        }
        let d = match &old {
            Some(o) => patch::diff(o, &new),
            None => Some(new),
        };
        let Some(d) = d else { return };
        let visible = match self.kind(c) {
            Kind::Single => d,
            Kind::Many => Value::Object(Map::from_iter([(node.to_string(), d)])),
        };
        self.fan_patch(c, &visible);
    }

    pub(super) fn is_visible(&self, c: &ContractId, node: &str) -> bool {
        match self.kind(c) {
            Kind::Single => self.chosen(c).as_deref() == Some(node),
            Kind::Many => true,
        }
    }

    /// A provider left: its states go, its consumers see absent (or, for
    /// `many`, its key becomes null).
    pub(super) fn node_gone(&mut self, node: &str) {
        for p in self.peers.values_mut() {
            p.nodes.remove(node);
        }
        if let Some(n) = self.nodes.get_mut(node) {
            n.peer = None;
        }
        self.fail_pending_to(node);
        let gone: Vec<ContractId> = self
            .states
            .keys()
            .filter(|(_, p)| p == node)
            .map(|(c, _)| c.clone())
            .collect();
        for c in gone {
            let visible = self.is_visible(&c, node);
            self.states.remove(&(c.clone(), node.to_string()));
            if !visible {
                continue;
            }
            match (self.kind(&c), self.view(&c)) {
                (Kind::Many, Ok(_)) => self.fan_patch(
                    &c,
                    &Value::Object(Map::from_iter([(node.to_string(), Value::Null)])),
                ),
                _ => self.resend(&c),
            }
        }
    }
}

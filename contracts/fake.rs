//! A contract's fake provider: a named scenario's state, and per command
//! what it answers, how the state changes and which event it sends. The
//! same files feed the Rust fake (tests, VM checks) and the generated QML
//! (`Network { fake: "connected" }` in the gallery and probes).

use std::collections::BTreeMap;

use serde::Deserialize;
use serde_json::Value;
use spectra_router::{NodeHandle, Out, Outcome};

#[derive(Clone, Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Scenario {
    #[serde(skip)]
    pub name: String,
    pub about: String,
    pub state: Value,
    /// By command name; a command not listed answers ok and changes nothing.
    #[serde(default)]
    pub on: BTreeMap<String, Reaction>,
}

#[derive(Clone, Debug, Default, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Reaction {
    #[serde(default)]
    pub result: Option<Outcome>,
    #[serde(default)]
    pub patch: Option<Value>,
    #[serde(default)]
    pub event: Option<FakeEvent>,
}

#[derive(Clone, Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct FakeEvent {
    pub name: String,
    #[serde(default)]
    pub data: Value,
}

impl Scenario {
    pub fn parse(name: &str, json: &str) -> anyhow::Result<Scenario> {
        let mut s: Scenario = serde_json::from_str(json)?;
        s.name = name.into();
        Ok(s)
    }

    /// What `command` does: its result, then the patch and the event.
    pub fn react(&self, command: &str) -> Reaction {
        self.on.get(command).cloned().unwrap_or_default()
    }
}

/// Runs `scenario` as the provider of `contract` (a daemon node's body).
pub async fn run(h: NodeHandle, contract: &str, scenario: Scenario) -> anyhow::Result<()> {
    h.publish(contract, scenario.state.clone());
    while let Some(m) = h.next().await {
        if let Out::Command { id, name, .. } = m {
            let r = scenario.react(&name);
            h.reply(id, r.result.unwrap_or_else(Outcome::ok));
            if let Some(p) = r.patch {
                h.publish(contract, p);
            }
            if let Some(e) = r.event {
                h.event(contract, &e.name, e.data);
            }
        }
    }
    Ok(())
}

/// `run` as a router factory, for tests and fake daemons.
pub fn factory(contract: &'static str, scenario: Scenario) -> spectra_router::Factory {
    std::sync::Arc::new(move |h| Box::pin(run(h, contract, scenario.clone())))
}

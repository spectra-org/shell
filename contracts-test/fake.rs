//! A fake scenario (`spectra_contracts::fake`) run as a daemon node that
//! provides its contract: for tests and fake daemons.

use spectra_contracts::fake::Scenario;
use spectra_router::{NodeHandle, Out, Outcome};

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

/// `run` as a router factory.
pub fn factory(contract: &'static str, scenario: Scenario) -> spectra_router::Factory {
    std::sync::Arc::new(move |h| Box::pin(run(h, contract, scenario.clone())))
}

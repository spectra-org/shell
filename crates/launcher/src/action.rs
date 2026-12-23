//! `launcher.power` (166): a rule (or idle's suspend stage) runs a power
//! row's command, as the launcher would, whether or not the launcher lists
//! the row. Lock goes to the lock; log out is the shell's and can't be.

use spectra_core::bus::{Bus, Event};

use crate::Config;
use crate::commands::power::{PowerAction, PowerAvail};
use crate::commands::runner::Runner;

/// What `a` runs; an error says why it can't.
pub fn argv(cfg: &Config, avail: PowerAvail, a: PowerAction) -> Result<Vec<String>, String> {
    if !a.available(avail) {
        return Err(format!("logind does not allow {}", a.key()));
    }
    cfg.power
        .commands
        .get(&a)
        .cloned()
        .or_else(|| a.default_command())
        .map(crate::commands::home_words_env)
        .ok_or_else(|| format!("{} is the shell's, not a rule's", a.key()))
}

pub fn run(
    bus: &Bus,
    cfg: &Config,
    avail: PowerAvail,
    runner: &dyn Runner,
    params: &serde_json::Value,
    cause: &[String],
) {
    let rule = cause.last().cloned().unwrap_or_default();
    let fail = |error: String| {
        eprintln!("launcher: launcher.power: {error}");
        bus.publish(Event::ActionFailed {
            rule: rule.clone(),
            error,
        });
    };
    let a: PowerAction = match serde_json::from_value(params.clone()) {
        Ok(a) => a,
        Err(e) => return fail(format!("{params}: {e}")),
    };
    if a == PowerAction::Lock {
        bus.publish(Event::LockRequest);
        return;
    }
    match argv(cfg, avail, a) {
        Ok(argv) => {
            eprintln!("launcher: running power.{} for {rule}", a.key());
            if let Err(e) = runner.run(&spectra_core::launch::Launch {
                name: crate::commands::runner::row_name(&argv),
                argv: argv.clone(),
                cwd: None,
                env: Default::default(),
            }) {
                fail(format!("could not start {}: {e}", argv[0]));
            }
        }
        Err(e) => fail(e),
    }
}

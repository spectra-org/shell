//! A command run once to its end: a click's, the menu's, a menu row's.
//! stderr goes to the plugin's log; a failure is logged, never shown in
//! the bar.

use std::sync::Arc;
use std::time::Duration;

use spectra_core::rt::time::timeout;

use crate::log::PluginLog;
use crate::ports::spawn::{Out, Spawner};
use crate::program::Program;

/// The longest a click's or the menu's command may take.
pub const TIMEOUT: Duration = Duration::from_secs(30);

/// Its stdout lines, or why it failed (also in the log).
pub async fn run(
    spawner: &Arc<dyn Spawner>,
    prog: &Program,
    what: &str,
    cmd: &str,
    log: &PluginLog,
) -> Result<Vec<String>, String> {
    let env = prog.env();
    let r = async {
        let mut p = spawner
            .shell(&prog.line(cmd), &env)
            .map_err(|e| format!("can't start: {e}"))?;
        let mut out = Vec::new();
        loop {
            match p.next().await {
                Out::Stdout(l) => out.push(l),
                Out::Stderr(l) => log.line(&l),
                Out::Exit(Some(0)) => return Ok(out),
                Out::Exit(c) => {
                    return Err(c.map_or("killed by a signal".into(), |c| format!("exit {c}")));
                }
            }
        }
    };
    let r = match timeout(TIMEOUT, r).await {
        Ok(r) => r,
        Err(_) => Err(format!("took over {} s; killed", TIMEOUT.as_secs())),
    };
    if let Err(e) = &r {
        log.line(&format!("{what} failed: {e}"));
    }
    r
}

//! `[[welcome.extra]]`: your own checks, an argv each (no shell), exit 0
//! is OK. Killed after the timeout; no input, output dropped.

use std::process::Stdio;
use std::time::Duration;

use spectra_core::model::{CheckStatus, WelcomeCheck};
use spectra_core::rt::process::Command;

use crate::config::Extra;

pub const TIMEOUT: Duration = Duration::from_secs(5);

pub async fn run(i: usize, e: &Extra, limit: Duration) -> WelcomeCheck {
    let (status, detail) = outcome(&e.check, limit).await;
    WelcomeCheck {
        id: format!("extra:{i}"),
        label: e.name.clone(),
        status,
        detail,
        fix: e.fix.clone(),
        help: e.help.clone(),
    }
}

async fn outcome(argv: &[String], limit: Duration) -> (CheckStatus, String) {
    let Some((bin, args)) = argv.split_first() else {
        return (CheckStatus::Fail, "no command".into());
    };
    let out = Command::new(bin)
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .kill_on_drop(true)
        .status();
    match spectra_core::rt::time::timeout(limit, out).await {
        Err(_) => (
            CheckStatus::Fail,
            format!("{bin}: no answer in {} s", limit.as_secs()),
        ),
        Ok(Err(e)) => (CheckStatus::Fail, format!("{bin}: {e}")),
        Ok(Ok(s)) if s.success() => (CheckStatus::Ok, String::new()),
        Ok(Ok(s)) => (
            CheckStatus::Fail,
            s.code().map_or(format!("{bin}: stopped by a signal"), |c| {
                format!("{bin}: exit {c}")
            }),
        ),
    }
}

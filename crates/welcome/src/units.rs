//! Port and adapter for the systemd user manager: start a unit, ask whether
//! it is active, read a property. Tests use a fake; nothing else in the
//! crate runs systemctl.

use std::future::Future;
use std::pin::Pin;
use std::time::Duration;

use spectra_core::rt::process::Command;

pub type BoxFut<'a, T> = Pin<Box<dyn Future<Output = T> + Send + 'a>>;

/// Started by the vault on the first unlock, by the daemon at login once
/// the welcome is done, on its Skip/Done, or after the timeout (AS1).
pub const SIGNED_IN: &str = "spectra-signed-in.target";

pub trait Units: Send + Sync {
    /// Starts `unit` without waiting for it (`--no-block`).
    fn start<'a>(&'a self, unit: &'a str) -> BoxFut<'a, anyhow::Result<()>>;
    fn is_active<'a>(&'a self, unit: &'a str) -> BoxFut<'a, bool>;
    /// One property's value (`PartOf`); `None` when systemd does not answer.
    fn property<'a>(&'a self, unit: &'a str, prop: &'a str) -> BoxFut<'a, Option<String>>;
}

/// `systemctl --user`, each call at most 5 s.
pub struct Systemctl;

const LIMIT: Duration = Duration::from_secs(5);

async fn systemctl(args: &[&str]) -> anyhow::Result<std::process::Output> {
    let out = Command::new("systemctl")
        .arg("--user")
        .args(args)
        .stdin(std::process::Stdio::null())
        .kill_on_drop(true)
        .output();
    spectra_core::rt::time::timeout(LIMIT, out)
        .await
        .map_err(|_| anyhow::anyhow!("systemctl {} timed out", args.join(" ")))?
        .map_err(Into::into)
}

impl Units for Systemctl {
    fn start<'a>(&'a self, unit: &'a str) -> BoxFut<'a, anyhow::Result<()>> {
        Box::pin(async move {
            let out = systemctl(&["start", "--no-block", unit]).await?;
            if out.status.success() {
                return Ok(());
            }
            let err = String::from_utf8_lossy(&out.stderr);
            anyhow::bail!("systemctl start {unit}: {}", err.trim())
        })
    }

    fn is_active<'a>(&'a self, unit: &'a str) -> BoxFut<'a, bool> {
        Box::pin(async move {
            systemctl(&["is-active", "--quiet", unit])
                .await
                .is_ok_and(|o| o.status.success())
        })
    }

    fn property<'a>(&'a self, unit: &'a str, prop: &'a str) -> BoxFut<'a, Option<String>> {
        Box::pin(async move {
            let out = systemctl(&["show", "--value", "-p", prop, unit])
                .await
                .ok()?;
            out.status
                .success()
                .then(|| String::from_utf8_lossy(&out.stdout).trim().to_string())
        })
    }
}

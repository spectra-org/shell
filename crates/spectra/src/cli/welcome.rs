//! `spectra welcome [open|status|reset]` and `spectra after-unlock -- <cmd…>`.

use std::path::Path;
use std::time::Duration;

use clap::Subcommand;
use spectra_welcome::units::{SIGNED_IN, Systemctl, Units};

use super::{connect, next_state, send};

#[derive(Subcommand, Clone, Copy)]
pub enum WelcomeCmd {
    /// Open the welcome (the default).
    Open,
    /// Print `state.welcome` as JSON (done, the keys, the last checks).
    Status,
    /// Forget that it was finished: it shows again on the next login.
    Reset,
}

pub async fn run(path: &Path, cmd: Option<WelcomeCmd>) -> anyhow::Result<()> {
    let op = match cmd.unwrap_or(WelcomeCmd::Open) {
        WelcomeCmd::Status => {
            let (mut lines, _w) = connect(path).await?;
            let s: serde_json::Value = serde_json::from_str(&next_state(&mut lines).await?)?;
            println!("{}", s.get("welcome").unwrap_or(&serde_json::Value::Null));
            return Ok(());
        }
        WelcomeCmd::Open => "open",
        WelcomeCmd::Reset => "reset",
    };
    send(path, serde_json::json!({ "type": "welcome", "op": op })).await
}

/// How often `after-unlock` asks systemd.
const POLL: Duration = Duration::from_secs(2);

/// Waits until `spectra-signed-in.target` is active, then execs `argv`.
pub async fn after_unlock(argv: Vec<String>) -> anyhow::Result<()> {
    wait_signed_in(&Systemctl, POLL).await;
    exec(argv)
}

pub async fn wait_signed_in(units: &dyn Units, poll: Duration) {
    while !units.is_active(SIGNED_IN).await {
        spectra_core::rt::time::sleep(poll).await;
    }
}

fn exec(argv: Vec<String>) -> anyhow::Result<()> {
    use std::os::unix::process::CommandExt;
    let (bin, args) = argv
        .split_first()
        .ok_or_else(|| anyhow::anyhow!("after-unlock: no command"))?;
    let e = std::process::Command::new(bin).args(args).exec();
    anyhow::bail!("after-unlock: {bin}: {e}")
}

#[cfg(test)]
mod tests {
    use std::sync::atomic::{AtomicU32, Ordering};

    use spectra_welcome::units::BoxFut;

    use super::*;

    /// Active from the third question on.
    struct Later(AtomicU32);

    impl Units for Later {
        fn start<'a>(&'a self, _: &'a str) -> BoxFut<'a, anyhow::Result<()>> {
            unreachable!("after-unlock never starts the target")
        }
        fn is_active<'a>(&'a self, unit: &'a str) -> BoxFut<'a, bool> {
            assert_eq!(unit, SIGNED_IN);
            let n = self.0.fetch_add(1, Ordering::SeqCst);
            Box::pin(async move { n >= 2 })
        }
        fn property<'a>(&'a self, _: &'a str, _: &'a str) -> BoxFut<'a, Option<String>> {
            Box::pin(async { None })
        }
    }

    #[spectra_core::rt::test]
    async fn waits_for_the_target() {
        let u = Later(AtomicU32::new(0));
        wait_signed_in(&u, Duration::from_millis(1)).await;
        assert_eq!(u.0.load(Ordering::SeqCst), 3);
    }

    #[test]
    fn no_command_is_an_error() {
        assert!(exec(Vec::new()).is_err());
    }
}

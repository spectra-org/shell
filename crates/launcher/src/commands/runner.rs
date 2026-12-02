//! Port and adapter for running a command's argv. Tests use a fake;
//! the daemon spawns it and reaps it in a thread.

use std::process::{Command, Stdio};

pub trait Runner: Send + Sync {
    fn run(&self, argv: &[String]) -> std::io::Result<()>;
}

/// Starts the argv (no stdin/stdout), waits for it in a thread (no zombies).
pub struct SpawnRunner;

impl Runner for SpawnRunner {
    fn run(&self, argv: &[String]) -> std::io::Result<()> {
        let (bin, args) = argv
            .split_first()
            .ok_or_else(|| std::io::Error::other("empty command"))?;
        let mut child = Command::new(bin)
            .args(args)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            // Its errors land in the daemon log.
            .stderr(Stdio::inherit())
            .spawn()?;
        std::thread::spawn(move || {
            let _ = child.wait();
        });
        Ok(())
    }
}

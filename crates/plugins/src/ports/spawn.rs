//! The port plugins' commands run through: tests give a fake, the daemon
//! `adapters::shell`.

use std::io;

use spectra_core::rt::BoxFuture;

/// What a running command gives, in order; `Exit` comes last.
#[derive(Clone, Debug, PartialEq)]
pub enum Out {
    Stdout(String),
    Stderr(String),
    /// Its exit code (`None`: killed by a signal).
    Exit(Option<i32>),
}

/// A running command. Dropping it kills it (its whole process group).
pub trait Proc: Send {
    /// The next line or the exit; after `Exit` it keeps answering `Exit`.
    fn next(&mut self) -> BoxFuture<'_, Out>;
    /// Queues one line for its stdin (`program` only); never blocks.
    /// False: no stdin, or it closed it.
    fn send(&mut self, _line: &str) -> bool {
        false
    }
}

pub trait Spawner: Send + Sync {
    /// Starts `sh -c <cmd>` with stdin closed; `env` added.
    fn shell(&self, cmd: &str, env: &[(String, String)]) -> io::Result<Box<dyn Proc>>;
    /// Starts a program directly (no shell) in its own process group with
    /// stdin, stdout and stderr piped (a process plugin, tier 3).
    fn program(&self, argv: &[String], env: &[(String, String)]) -> io::Result<Box<dyn Proc>>;
    /// Starts a program directly (no shell), e.g. `xdg-open <log>`; its
    /// output is dropped and nothing waits for it.
    fn detached(&self, argv: &[String]) -> io::Result<()>;
}

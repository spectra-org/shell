//! The interface every recorder adapter implements.

use std::io;
use std::path::PathBuf;

use crate::tools::BoxFuture;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Target {
    Monitor {
        name: String,
        fps: u32,
    },
    /// `geometry` is `WxH+X+Y`.
    Region {
        geometry: String,
        fps: u32,
    },
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RecordJob {
    pub target: Target,
    pub sound: bool,
    pub extra_args: Vec<String>,
    pub output: PathBuf,
}

/// How a recorder ended. `detail` reads well after "exited with".
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Exit {
    pub success: bool,
    pub detail: String,
}

pub trait Recorder: Send + Sync {
    fn name(&self) -> &'static str;
    /// Starts recording. It keeps running when the daemon stops.
    fn start(&self, job: RecordJob) -> io::Result<Box<dyn Recording>>;
    /// Takes over a running recorder from an earlier daemon. None if `pid` is
    /// gone or isn't this recorder.
    fn adopt(&self, pid: u32) -> Option<Box<dyn Recording>>;
    /// Starts a replay buffer: keeps the last `length_s` in memory,
    /// `Recording::save` writes it into `dir`. Not every recorder can.
    fn start_replay(&self, job: ReplayJob) -> io::Result<Box<dyn Recording>> {
        let _ = job;
        Err(io::Error::new(
            io::ErrorKind::Unsupported,
            "this recorder has no replay buffer",
        ))
    }
}

/// A replay buffer of one monitor.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ReplayJob {
    pub monitor: String,
    pub fps: u32,
    pub length_s: u32,
    pub sound: bool,
    pub dir: PathBuf,
}

pub trait Recording: Send {
    fn pid(&self) -> u32;
    /// Asks it to finish the file and exit.
    fn stop(&mut self) -> io::Result<()>;
    /// Pauses or resumes.
    fn pause(&mut self) -> io::Result<()>;
    /// Ends it at once, for one that ignored `stop`.
    fn kill(&mut self) -> io::Result<()>;
    /// Resolves when it has exited. Cancel-safe.
    fn wait(&mut self) -> BoxFuture<'_, Exit>;
    /// A replay buffer writes what it holds.
    fn save(&mut self) -> io::Result<()> {
        Err(io::Error::new(io::ErrorKind::Unsupported, "not a replay"))
    }
}

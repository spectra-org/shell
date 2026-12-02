//! Capture module: screenshot after-capture steps and recording.
//! Tools run in spawned tasks, so an event loop never awaits one.

pub mod feature;
pub use feature::CaptureFeature;

pub mod adapters;
pub mod clips;
pub mod config;
pub mod names;
pub mod record;
pub mod recorder;
pub mod screenshot;
pub mod tools;

pub use config::{After, RECORDERS, RecordConfig, ScreenshotConfig};
pub use record::{run_record, state_file};
pub use recorder::{Exit, RecordJob, Recorder, Recording, ReplayJob, Target};
pub use screenshot::{MonitorsFn, run_screenshot, temp_dir};
pub use tools::{Tools, system_tools};

#[cfg(test)]
mod tests;

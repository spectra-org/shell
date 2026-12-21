//! Tier 1, command modules (`[[bar.custom]]`): the line format, the menu,
//! the runner and the clicks.

pub mod actions;
pub mod line;
pub mod menu;
pub mod oneshot;
pub mod runner;

use spectra_core::model::{CustomMode, CustomModule};

/// Settings' one line on what it runs.
pub fn describe(m: &CustomModule) -> String {
    match m.mode {
        CustomMode::Stream => format!("{} · stream", m.exec),
        CustomMode::Interval => format!("{} · every {} s", m.exec, m.interval),
    }
}

//! The idle dim stage (`Event::Dim`): the panels' backlight down to a
//! percent of its value and back, without touching `state.brightness` (the
//! OSD stays quiet; the value to come back to stays the user's).

use crate::{Backend, State};

impl State {
    pub(crate) fn dim(&mut self, percent: Option<u8>) {
        // The writes back settle within a moment; until then sysfs reads are ours.
        self.dimmed = Some(percent.is_none().then(|| {
            spectra_core::rt::time::Instant::now() + std::time::Duration::from_millis(1500)
        }));
        for (name, backend) in &self.backends {
            if !matches!(backend, Backend::Backlight { .. }) {
                continue;
            }
            let (Some(w), Some(&v)) = (self.writers.get(name), self.values.get(name)) else {
                continue;
            };
            let to = match percent {
                Some(p) => ((u32::from(v) * u32::from(p) + 50) / 100).max(1) as u8,
                None => v,
            };
            w.tx.send_replace(to);
        }
    }
}

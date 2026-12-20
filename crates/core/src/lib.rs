extern crate self as spectra_core;

pub mod bus;
pub mod choices;
pub mod displays;
pub mod feature;
pub mod launch;
/// Atomic small-file writes, shared with the app services.
pub use spectra_servicekit::fsutil;
mod game;
pub mod model;
/// The calendar types live in the calendar app.
pub use spectra_calendar_core::model as calendar;
/// The music types live in the music app.
pub use spectra_music_core::model as music;
pub mod protocol;
pub mod reactions;
pub mod slice;
/// The runtime facade (`spectra-rt`).
pub mod rt {
    pub use spectra_macros::test;
    pub use spectra_rt::*;
}
pub use spectra_rt::select;

crate::part!(calendar::CalendarInfo = "calendar");

crate::part!(music::MusicInfo = "music");

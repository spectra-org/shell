//! How often the panel samples: slower in battery mode (166), where a
//! number a few seconds older costs nothing and every wakeup costs power.

use std::time::Duration;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Pace {
    /// CPU, RAM and GPU.
    pub tick: Duration,
    /// MangoHud's log is read this often...
    pub fps_tick: Duration,
    /// ...and FPS goes out every this many reads.
    pub fps_publish_every: u32,
}

impl Pace {
    pub fn new(battery_mode: bool) -> Pace {
        if battery_mode {
            Pace {
                tick: Duration::from_secs(5),
                fps_tick: Duration::from_secs(1),
                fps_publish_every: 1,
            }
        } else {
            Pace {
                tick: Duration::from_secs(2),
                fps_tick: Duration::from_millis(250),
                fps_publish_every: 4,
            }
        }
    }
}

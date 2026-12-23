//! The state cache: the parts of the state the shell needs to draw the
//! desktop (wallpapers, bar, dock, look, theme, monitor roles, the media and
//! weather widgets' settings, the lock's config for `at_start`), written to
//! `$XDG_STATE_HOME/spectra/state-cache.json` whenever they change. The
//! shell shows it until the daemon answers, so the first frame has the wallpaper and the bar even
//! with no daemon yet (tools/dev --watch) or between two daemons. Nothing
//! private: no notifications, track, window, game or calendar data.

use std::path::PathBuf;
use std::time::Duration;

use serde_json::{Map, Value};
use spectra_core::bus::Bus;
use spectra_core::model::{
    BarInfo, DockInfo, LockInfo, LookInfo, MediaInfo, ThemeInfo, WallpaperMap, WeatherInfo,
};
use spectra_core::protocol::State;
use spectra_core::rt::sync::broadcast::error::RecvError;
use spectra_core::slice::Part;

pub const FILE: &str = "state-cache.json";
/// The file's format; the shell ignores any other.
pub const VERSION: u32 = 1;
/// Changes within this window are written once.
pub const DEBOUNCE: Duration = Duration::from_millis(500);

/// The parts the file holds, unchanged, besides `version` and `roles`.
const PARTS: [&str; 8] = [
    WallpaperMap::KEY,
    LockInfo::KEY,
    BarInfo::KEY,
    DockInfo::KEY,
    LookInfo::KEY,
    ThemeInfo::KEY,
    MediaInfo::KEY,
    WeatherInfo::KEY,
];

/// What the file holds: the matching `state` fields.
#[derive(Clone, Debug, PartialEq)]
pub struct Cache(Map<String, Value>);

impl Cache {
    pub fn of(s: &State) -> Cache {
        let mut m = Map::new();
        m.insert("version".into(), VERSION.into());
        m.insert(
            "roles".into(),
            serde_json::to_value(&s.roles).unwrap_or_default(),
        );
        for k in PARTS {
            if let Some(v) = s.part(k) {
                m.insert(k.into(), v.clone());
            }
        }
        Cache(m)
    }
}

/// Folds the bus into a state and writes its cache to `path` (atomically)
/// once the wallpaper and the bar are known, then after every change
/// (debounced). A write error is logged once and tried again next change.
pub fn run(bus: Bus, path: PathBuf) -> impl Future<Output = anyhow::Result<()>> {
    let mut rx = bus.subscribe();
    async move {
        let mut state = State::default();
        let mut ready = crate::startup::FirstState::default();
        let mut known = false;
        let mut written: Option<Cache> = None;
        let mut due: Option<spectra_core::rt::time::Instant> = None;
        let mut warned = false;
        loop {
            let at = due;
            let wait = async move {
                match at {
                    Some(t) => spectra_core::rt::time::sleep_until(t).await,
                    None => std::future::pending().await,
                }
            };
            spectra_core::select! {
                ev = rx.recv() => match ev {
                    Ok(e) => {
                        let opened = !known && ready.see(&e);
                        known |= opened;
                        if (state.apply(&e) || opened) && known && due.is_none() {
                            due = Some(spectra_core::rt::time::Instant::now() + DEBOUNCE);
                        }
                    }
                    Err(RecvError::Lagged(_)) => {}
                    Err(RecvError::Closed) => return Ok(()),
                },
                () = wait => {
                    due = None;
                    let cache = Cache::of(&state);
                    if written.as_ref() == Some(&cache) {
                        continue;
                    }
                    let json = serde_json::to_string(&cache.0)?;
                    match spectra_core::fsutil::write_atomic(&path, &json) {
                        Ok(()) => {
                            written = Some(cache);
                            warned = false;
                        }
                        Err(e) if !warned => {
                            eprintln!("state cache: could not write {}: {e}", path.display());
                            warned = true;
                        }
                        Err(_) => {}
                    }
                }
            }
        }
    }
}

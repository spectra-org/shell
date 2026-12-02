//! Config paths that point nowhere: shown once at start.

use spectra_core::bus::{Bus, Event};

use crate::config::Config;

/// A typo in a config path would otherwise fall through to the next rule
/// silently. A missing private folder hides nothing during a share, so it
/// is also shown as a notification.
pub(crate) fn warn_missing(cfg: &Config, bus: &Bus) {
    for w in cfg.missing_private() {
        bus.publish(Event::Notice {
            summary: "Wallpaper: private folder not found".into(),
            body: w,
        });
    }
    let named = cfg.default.iter().map(|p| ("default".to_string(), p));
    let modes = cfg.modes.iter().map(|(m, p)| (format!("modes.{m}"), p));
    for (key, p) in named.chain(modes) {
        let abs = cfg.abs(p);
        if !abs.is_file() {
            eprintln!("wallpaper: {key} = {p:?}: {} is not a file", abs.display());
        }
    }
}

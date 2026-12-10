//! Widget monitors, mode visibility and the pause flag for media.

use spectra_core::model::{MediaInfo, MediaWidgetInfo, Monitor, Roles, widget_monitors_for};
use spectra_core::reactions::{Settings, get};

use crate::{Config, Player};

/// `settings`: `media.hidden` and `media.paused` as the modes hold them.
pub fn media_info(
    cfg: &Config,
    monitors: &[Monitor],
    roles: &Roles,
    settings: &Settings,
    screens_off: bool,
) -> MediaInfo {
    let targets = cfg.widget.single_monitor.apply(
        widget_monitors_for("media", &cfg.widget.monitor, monitors, roles),
        monitors,
    );
    let hidden = get(settings, "hidden", false);
    let pause = get(settings, "paused", false) || (cfg.pause_on_idle && screens_off);
    MediaInfo {
        enable: cfg.enable,
        player: match cfg.player {
            Player::Follow => "follow",
            Player::Prefer => "prefer",
        }
        .into(),
        prefer: cfg.prefer.clone(),
        widget: MediaWidgetInfo {
            enable: cfg.widget.enable,
            monitor: cfg.widget.monitor.clone(),
            monitors: targets,
            position: cfg.widget.position.as_str().into(),
            size: cfg.widget.size,
            show_idle: cfg.widget.show_idle,
            follow: cfg.widget.follow.as_str().into(),
            follow_monitors: cfg.widget.follow_monitors.clone(),
            follow_targets: roles.select_ordered(&cfg.widget.follow_monitors, monitors),
            place: cfg.widget.place.as_str().into(),
            dock: cfg.widget.dock.as_str().into(),
            switcher: cfg.widget.switcher.as_str().into(),
            look: cfg.widget.look.as_str().into(),
            lyrics: cfg.widget.lyrics,
            shuffle: cfg.widget.shuffle,
            spoken_bar: cfg.widget.spoken_bar.as_str().into(),
        },
        hidden,
        pause,
    }
}

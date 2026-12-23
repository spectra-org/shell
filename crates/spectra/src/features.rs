//! The daemon's one list of features, in start order, and the little wiring
//! between them. The only place that names them all.

use std::sync::Arc;
use std::time::Duration;

use spectra_capture::CaptureFeature;
use spectra_core::bus::{Bus, Event};
use spectra_core::feature::{Ctx, Dirs, Feature, Task};
use spectra_core::model::{AppsInfo, CompatInfo, DockInfo, PolkitInfo, SettingsOpen, WindowInfo};
use spectra_launcher::commands::power::PowerAvail;
use spectra_launcher::commands::{Features, runner::SpawnRunner};

use crate::config::Config;
use crate::state_cache;

/// Every feature's tasks for `cfg`, each already subscribed to `bus`.
/// `first`: the daemon's start, not a reload.
pub async fn start(bus: Bus, cfg: Config, first: bool) -> anyhow::Result<Vec<Task>> {
    let ctx = Ctx {
        bus,
        dirs: Dirs::from_env(),
        first,
    };
    let features = list(cfg)?;
    // First, so a state never misses a part (startup::FirstState waits for it).
    let defaults = defaults(&features);
    let bus = ctx.bus.clone();
    let mut tasks: Vec<Task> = vec![Box::pin(async move {
        bus.publish(defaults);
        std::future::pending().await
    })];
    for f in features {
        tasks.extend(f.start(&ctx)?);
    }
    Ok(tasks)
}

/// Every part's default (`Event::Defaults`).
pub fn defaults(features: &[Box<dyn Feature>]) -> Event {
    Event::Defaults(features.iter().flat_map(|f| f.defaults()).collect())
}

/// The features of `cfg`, in start order.
pub fn list(cfg: Config) -> anyhow::Result<Vec<Box<dyn Feature>>> {
    let clips = spectra_capture::clips::Config {
        enable: cfg.gaming.clips.enable,
        length_s: cfg.gaming.clips.length_s,
        dir: cfg.gaming.clips.dir.clone(),
    };
    let capture = CaptureFeature::new(
        cfg.screenshot,
        cfg.record,
        clips,
        Arc::new(|| Box::pin(spectra_hyprland::capture_monitors())),
    )?;
    let launcher = spectra_launcher::LauncherFeature {
        cfg: cfg.launcher,
        deps: spectra_launcher::Deps {
            features: Features {
                notifications: cfg.notifications.enable,
                screenshot: capture.screenshot_on(),
                record: capture.record_on(),
            },
            probe: Some(Box::pin(power_avail())),
            runner: Arc::new(SpawnRunner),
        },
    };
    let notifications_on = cfg.notifications.enable;
    let reactions = (cfg.reactions, cfg.modes, cfg.rules, cfg.user_rules);
    let share = cfg.privacy.share;
    let mut core = CoreFeature {
        dock: DockInfo {
            separate: cfg.dock.separate,
            retract: cfg.dock.retract,
            stay_open: cfg.dock.stay_open,
            open: cfg.dock.open,
        },
        compat: CompatInfo {
            caelestia_shortcuts: cfg.compat.caelestia_shortcuts,
        },
        polkit: PolkitInfo {
            enable: cfg.polkit.enable,
            details: cfg.polkit.details,
        },
        window: WindowInfo {
            decorations: cfg.window.decorations,
        },
        apps: cfg.apps,
        warnings: cfg.warnings,
        set: cfg.set,
    };
    let mut fs: Vec<Box<dyn Feature>> = vec![
        Box::new(capture),
        Box::new(spectra_gaming::GamingFeature(cfg.gaming)),
        Box::new(spectra_stats::StatsFeature(cfg.stats)),
        Box::new(spectra_sharing::SharingFeature(spectra_sharing::Config {
            show_delay_ms: cfg.sharing.show_delay_ms,
            hide_delay_ms: cfg.sharing.hide_delay_ms,
            indicator: cfg.sharing.indicator,
        })),
        Box::new(spectra_monitors::MonitorsFeature {
            cfg: cfg.monitors,
            displays: cfg.displays,
            backend: displays_backend(),
        }),
        Box::new(spectra_notifications::NotificationsFeature(
            cfg.notifications,
        )),
        Box::new(launcher),
        Box::new(spectra_plugins::PluginsFeature {
            custom: cfg.bar.custom.clone(),
            plugins: cfg.plugins,
            placed: cfg.bar.placed(),
        }),
        Box::new(spectra_bar::BarFeature(cfg.bar)),
        Box::new(spectra_wallpaper::WallpaperFeature(cfg.wallpaper)),
        Box::new(spectra_lock::LockFeature(cfg.lock)),
        Box::new(spectra_power::PowerFeature(cfg.power)),
        Box::new(spectra_radios::RadiosFeature(cfg.radios)),
        Box::new(spectra_fingerprint::FingerprintFeature(cfg.fingerprint)),
        Box::new(spectra_idle::IdleFeature(cfg.idle)),
        Box::new(spectra_osd::OsdFeature(cfg.osd)),
        Box::new(spectra_theme::ThemeFeature {
            theme: cfg.theme,
            look: cfg.look,
        }),
    ];
    let core_at = fs.len();
    fs.extend::<[Box<dyn Feature>; 13]>([
        Box::new(spectra_media::MediaFeature(cfg.media)),
        Box::new(spectra_clock::ClockFeature(cfg.clock)),
        Box::new(spectra_welcome::WelcomeFeature {
            cfg: cfg.welcome,
            notifications: notifications_on,
        }),
        Box::new(spectra_brightness::BrightnessFeature(cfg.brightness)),
        Box::new(spectra_weather::WeatherFeature(cfg.weather)),
        Box::new(spectra_calendar_client::CalendarFeature),
        Box::new(spectra_music_client::MusicFeature),
        Box::new(spectra_home_client::HomeFeature),
        Box::new(spectra_vault_client::VaultFeature),
        Box::new(spectra_connect_client::ConnectFeature),
        Box::new(spectra_nextcloud_client::NextcloudFeature),
        Box::new(spectra_hyprland::HyprlandFeature(
            spectra_hyprland::Config { lid: cfg.lid },
        )),
        Box::new(spectra_audio::AudioFeature),
    ]);
    let (r, m, ru, u) = &reactions;
    let src = spectra_rules::Source {
        reactions: r,
        modes: m,
        rules: ru,
        share: &share,
        user: u,
    };
    // The core part is inserted below, after its warnings are complete.
    let reg = registry(&fs).merge(core.reactions());
    let rules = spectra_rules::RulesFeature(spectra_rules::compile(src, reg));
    core.warnings.extend(rules.0.warnings.iter().cloned());
    core.warnings
        .extend(rules.0.privacy.iter().map(|p| format!("privacy: {p}")));
    fs.insert(core_at, Box::new(core));
    fs.insert(0, Box::new(rules));
    Ok(fs)
}

/// The reactions of `cfg` as the daemon would run them (`spectra rules`).
pub fn compiled(cfg: Config) -> anyhow::Result<spectra_rules::Compiled> {
    let (r, m, ru, u) = (
        cfg.reactions.clone(),
        cfg.modes.clone(),
        cfg.rules.clone(),
        cfg.user_rules.clone(),
    );
    let cfg_share = cfg.privacy.share.clone();
    let fs = list(cfg)?;
    let src = spectra_rules::Source {
        reactions: &r,
        modes: &m,
        rules: &ru,
        share: &cfg_share,
        user: &u,
    };
    Ok(spectra_rules::compile(src, registry(&fs)))
}

/// Every feature's trigger, condition and action kinds and settings.
pub fn registry(features: &[Box<dyn Feature>]) -> spectra_core::reactions::Registry {
    features.iter().fold(
        Default::default(),
        |r: spectra_core::reactions::Registry, f| r.merge(f.reactions()),
    )
}

/// The daemon's own part: the core config keys as state, and the state
/// cache for the shell's next start, and the settings window's opener.
struct CoreFeature {
    dock: DockInfo,
    compat: CompatInfo,
    polkit: PolkitInfo,
    window: WindowInfo,
    apps: AppsInfo,
    warnings: Vec<String>,
    set: toml::Table,
}

impl Feature for CoreFeature {
    fn name(&self) -> &'static str {
        "core"
    }

    spectra_core::parts!(
        CompatInfo,
        DockInfo,
        PolkitInfo,
        WindowInfo,
        AppsInfo,
        SettingsOpen
    );

    fn reactions(&self) -> spectra_core::reactions::Registry {
        spectra_core::reactions::Registry::new().setting(
            "privacy.polkit",
            "The polkit dialog hides its message (pkexec names the program there)",
            false,
        )
    }

    fn start(self: Box<Self>, ctx: &Ctx) -> anyhow::Result<Vec<Task>> {
        // Logged once per config load, kept in the state (094).
        for w in &self.warnings {
            eprintln!("spectra: config warning: {w}");
        }
        let settings = crate::settings::run(ctx.bus.clone(), &self.set);
        let bus = ctx.bus.clone();
        let publish = async move {
            bus.publish(Event::slice(self.compat));
            bus.publish(Event::slice(self.dock));
            bus.publish(Event::slice(self.polkit));
            bus.publish(Event::slice(self.window));
            bus.publish(Event::slice(self.apps));
            bus.publish(Event::ConfigWarnings(self.warnings));
            std::future::pending().await
        };
        let cache = state_cache::run(ctx.bus.clone(), ctx.dirs.state(state_cache::FILE)?);
        Ok(vec![Box::pin(publish), Box::pin(cache), Box::pin(settings)])
    }
}

/// What logind allows for the launcher's power rows (095); none when the
/// system bus doesn't answer within 3 s.
async fn power_avail() -> PowerAvail {
    match spectra_core::rt::time::timeout(
        Duration::from_secs(3),
        spectra_lock::logind::power_caps(),
    )
    .await
    {
        Ok(Ok((hibernate, firmware))) => PowerAvail {
            hibernate,
            firmware,
        },
        Ok(Err(e)) => {
            eprintln!("launcher: no logind ({e}); no hibernate or firmware rows");
            PowerAvail::default()
        }
        Err(_) => {
            eprintln!("launcher: logind timed out; no hibernate or firmware rows");
            PowerAvail::default()
        }
    }
}

/// Display settings on Hyprland, the kept file in Spectra's state; none
/// without a state dir.
fn displays_backend() -> Option<Arc<dyn spectra_core::displays::DisplayBackend>> {
    let file = spectra_core::feature::Dirs::from_env()
        .state("displays.lua")
        .ok()?;
    Some(Arc::new(spectra_hyprland::displays::HyprDisplays { file }))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_are_unique() {
        let cfg = Config::default();
        let fs = list(cfg).unwrap();
        let mut names: Vec<_> = fs.iter().map(|f| f.name()).collect();
        let n = names.len();
        names.sort();
        names.dedup();
        assert_eq!(names.len(), n, "{names:?}");
    }
}

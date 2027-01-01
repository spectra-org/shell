//! Reading the file: parse it, fill the design's slots, collect warnings and
//! validate each feature's table.

use anyhow::Context;

use super::Config;

pub fn load_from(path: &std::path::Path) -> anyhow::Result<Config> {
    let text = match std::fs::read_to_string(path) {
        Ok(t) => t,
        // No file: the defaults, and still the user's rules.d.
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => String::new(),
        Err(e) => return Err(e).with_context(|| format!("reading {}", path.display())),
    };
    let mut cfg: Config =
        toml::from_str(&text).with_context(|| format!("parsing {}", path.display()))?;
    cfg.set = toml::from_str(&text).unwrap_or_default();
    // Plugin folders: `src`, or the `plugins` folder beside this file.
    let plugin_warnings = spectra_plugins::qml::discover::discover(
        &mut cfg.plugins,
        path.parent().unwrap_or(std::path::Path::new(".")),
    );
    // Minimal's layout fills its slots; unset, `[bar] entries` and
    // `[osd] entries` do.
    cfg.bar.layout = cfg.designs.minimal.layout.clone();
    cfg.osd.slot = cfg.designs.minimal.layout.osd.clone();
    let set = |table: &str| cfg.set.get(table).and_then(|t| t.get("entries")).is_some();
    let osd_twice = set("osd") && cfg.osd.slot.is_some();
    cfg.warnings = cfg.bar.layout_warnings(set("bar"));
    if osd_twice {
        cfg.warnings
            .push("designs.minimal.layout.osd replaces osd.entries (both set)".to_string());
    }
    cfg.warnings.extend(plugin_warnings);
    let (user, w) = spectra_rules::user::load(&spectra_rules::user::dir(path));
    cfg.user_rules = user;
    cfg.warnings.extend(w);
    cfg.warnings.extend(cfg.lock.drop_unknown_entries());
    cfg.warnings.extend(cfg.wallpaper.missing_private());
    cfg.gaming
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.launcher
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.bar
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    spectra_plugins::config::validate(&cfg.plugins, &cfg.bar.custom)
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.wallpaper
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.lock
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.media
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.osd
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.theme
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.brightness
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.weather
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.clock
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.welcome
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.calendar
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.music
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.connect
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.home
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.screenshot
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.record
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.idle
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.power
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.sharing
        .indicator
        .validate()
        .map_err(anyhow::Error::msg)
        .with_context(|| format!("invalid {}", path.display()))?;
    cfg.sharing
        .picker
        .validate()
        .with_context(|| format!("invalid {}", path.display()))?;
    Ok(cfg)
}

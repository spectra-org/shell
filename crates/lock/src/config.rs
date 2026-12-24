//! `[lock]`: the config keys, per-monitor overrides and their validation.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use anyhow::{anyhow, bail};
use serde::Deserialize;
use spectra_core::model::{
    FingerprintMode, LOCK_PRIVACY_DEFAULTS, LockBattery, LockFade, LockInfo, LockLayout,
    LockMotion, LockPrivacy, LockView, LockWidgets,
};

const ENTRIES: [&str; 8] = [
    "clock",
    "date",
    "password",
    "weather",
    "battery",
    "media",
    "calendar",
    "notifications",
];

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Lock on request (CLI, shortcut, idle, sleep); off: requests are ignored
    /// and no sleep inhibitor is held.
    pub enable: bool,
    /// Lock once at session start.
    pub at_start: bool,
    /// Once-per-session marker, resolved by the caller (not a config key).
    #[serde(skip)]
    pub at_start_marker: Option<PathBuf>,
    // The view fields mirror LockView: Default, base() and Override::apply change together.
    /// What the lockscreen shows, in order: `clock`, `date`, `password`, then the
    /// cards top to bottom (steady first: `weather`, `battery`, `media`, `calendar`,
    /// `notifications`); unknown ones are left out.
    pub entries: Vec<String>,
    /// `wallpaper` (that monitor's wallpaper, blurred), `color`, or an absolute image path.
    pub background: String,
    /// The background colour with `background = "color"`, opaque `#RRGGBB`.
    pub color: String,
    /// Blur radius of the background picture, 0-64 (0 = none).
    pub blur: u32,
    /// Where the password field goes: `main` (default), `focused`, `all`, or a
    /// monitor spec (role, port, `desc:`).
    pub input: String,
    /// Folder with the PAM files (absolute path); unset: the ones shipped with the shell.
    pub pam_dir: Option<String>,
    /// `auto`: a finger unlocks too, when fprintd has a reader and you an
    /// enrolled finger (PAM file `spectra-lock-fingerprint`); `off`: password only.
    pub fingerprint: FingerprintMode,
    /// A finger match this soon (ms, 0-10000) after the reader first asks,
    /// after a lock or a wake, is ignored and the reader asked again: a reader
    /// in the power button keeps the press that woke the machine. 0: off.
    #[schemars(range(max = 10000))]
    pub fingerprint_fresh_ms: u32,
    /// Animate lock and unlock.
    pub animation: bool,
    pub lock_from: LockFade,
    pub unlock_to: LockFade,
    /// `blur` (the desktop blurs into the lock, default) or `push` (it shrinks back, the lock slides up).
    pub animation_look: LockMotion,
    /// `split` (clock and field left, cards on the right edge), the only layout.
    pub layout: LockLayout,
    /// Write a timing log, lock-debug.log in the state dir.
    pub debug: bool,
    /// How entries are drawn: `cards` (default) or `chips`.
    pub widgets: LockWidgets,
    /// Privacy per entry, merged over the defaults.
    pub privacy: BTreeMap<String, LockPrivacy>,
    /// `[lock.battery]`: the battery and devices entry.
    pub battery: LockBattery,
    /// Commands (argv lists) run in order once locked, each capped at 10 s.
    pub on_lock: Vec<Vec<String>>,
    /// Commands (argv lists) run in order once unlocked, each capped at 10 s.
    pub on_unlock: Vec<Vec<String>>,
    /// Lock before the machine sleeps (holds a logind delay inhibitor).
    pub before_sleep: bool,
    /// How long sleep waits for the whole lock, in ms (0-4500, default 4000).
    pub sleep_wait_ms: u64,
    /// UPower is on the system bus, set by the probe (not a config key).
    #[serde(skip)]
    #[schemars(skip)]
    pub upower: bool,
    /// This is the daemon's first start (not a config reload): only then
    /// may `at_start` lock. Set by the caller (not a config key).
    #[serde(skip)]
    #[schemars(skip)]
    pub first_start: bool,
    /// `[[lock.monitors]]`: per-monitor overrides; the first whose `match` fits a monitor applies.
    pub monitors: Vec<Override>,
}

impl Default for Config {
    fn default() -> Self {
        let i = LockInfo::default();
        let v = i.default;
        Self {
            enable: i.enable,
            at_start: false,
            at_start_marker: None,
            entries: v.entries,
            background: v.background,
            color: v.color,
            blur: v.blur,
            input: i.input,
            pam_dir: i.pam_dir,
            fingerprint: FingerprintMode::Auto,
            fingerprint_fresh_ms: i.fingerprint_fresh_ms,
            animation: i.animation,
            lock_from: i.lock_from,
            unlock_to: i.unlock_to,
            animation_look: i.animation_look,
            layout: i.layout,
            debug: i.debug,
            widgets: i.widgets,
            privacy: BTreeMap::new(),
            battery: i.battery,
            on_lock: Vec::new(),
            on_unlock: Vec::new(),
            before_sleep: true,
            sleep_wait_ms: 4000,
            upower: i.upower,
            first_start: true,
            monitors: Vec::new(),
        }
    }
}

#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct Override {
    /// The monitor: a role (`main`, `comms`, `media`), a port name (`DP-3`) or
    /// `desc:<description prefix>`.
    #[serde(rename = "match")]
    pub matcher: String,
    /// This monitor's entries (replaces `[lock] entries`).
    pub entries: Option<Vec<String>>,
    /// This monitor's background (replaces `[lock] background`).
    pub background: Option<String>,
    /// This monitor's background colour (replaces `[lock] color`).
    pub color: Option<String>,
    /// This monitor's blur radius (replaces `[lock] blur`).
    pub blur: Option<u32>,
}

impl Override {
    /// Base with every `Some` field replacing the base's.
    pub fn apply(&self, base: &LockView) -> LockView {
        LockView {
            entries: self.entries.clone().unwrap_or_else(|| base.entries.clone()),
            background: self
                .background
                .clone()
                .unwrap_or_else(|| base.background.clone()),
            color: self.color.clone().unwrap_or_else(|| base.color.clone()),
            blur: self.blur.unwrap_or(base.blur),
        }
    }
}

fn bad_spec(spec: &str) -> bool {
    spec.is_empty() || spec == "desc:"
}

/// Removes unknown entries from `entries`; one warning per removed entry.
fn drop_unknown(entries: &mut Vec<String>, at: &str) -> Vec<String> {
    let mut warnings = Vec::new();
    entries.retain(|e| {
        let ok = ENTRIES.contains(&e.as_str());
        if !ok {
            warnings.push(format!("{at}: unknown entry {e:?} (left out)"));
        }
        ok
    });
    warnings
}

fn validate_view(v: &LockView) -> anyhow::Result<()> {
    for e in &v.entries {
        if !ENTRIES.contains(&e.as_str()) {
            bail!("entries: unknown entry {e:?}");
        }
    }
    let b = v.background.as_str();
    if !(b == "wallpaper" || b == "color" || Path::new(b).is_absolute()) {
        bail!("background must be \"wallpaper\", \"color\" or an absolute path, got {b:?}");
    }
    // Opaque only (#RRGGBB): the lock surface must never show what is under it.
    let c = v.color.as_str();
    let hex = c.strip_prefix('#').unwrap_or("");
    if hex.len() != 6 || !hex.chars().all(|ch| ch.is_ascii_hexdigit()) {
        bail!("color must be #RRGGBB, got {c:?}");
    }
    if v.blur > 64 {
        bail!("blur must be 0-64, got {}", v.blur);
    }
    Ok(())
}

fn validate_inner(cfg: &Config) -> anyhow::Result<()> {
    validate_view(&cfg.base())?;
    if bad_spec(&cfg.input) {
        bail!(
            "input {:?} must be \"all\", \"focused\" or a monitor spec",
            cfg.input
        );
    }
    if let Some(d) = &cfg.pam_dir
        && !Path::new(d).is_absolute()
    {
        bail!("pam_dir must be an absolute path, got {d:?}");
    }
    for (name, list) in [("on_lock", &cfg.on_lock), ("on_unlock", &cfg.on_unlock)] {
        if let Some(i) = list.iter().position(|argv| argv.is_empty()) {
            bail!("{name}[{i}] must not be empty");
        }
    }
    for k in cfg.privacy.keys() {
        if !LOCK_PRIVACY_DEFAULTS.iter().any(|(name, _)| name == k) {
            bail!(
                "privacy: {k:?} takes no privacy level (media, weather, calendar, notifications, battery)"
            );
        }
    }
    if cfg.fingerprint_fresh_ms > 10000 {
        bail!(
            "fingerprint_fresh_ms must be 0-10000, got {}",
            cfg.fingerprint_fresh_ms
        );
    }
    if cfg.sleep_wait_ms > 4500 {
        bail!("sleep_wait_ms must be 0-4500, got {}", cfg.sleep_wait_ms);
    }
    Ok(())
}

impl Config {
    /// The default view.
    pub fn base(&self) -> LockView {
        LockView {
            entries: self.entries.clone(),
            background: self.background.clone(),
            color: self.color.clone(),
            blur: self.blur,
        }
    }

    /// Unknown entries are left out instead of failing the config;
    /// returns a warning for each.
    pub fn drop_unknown_entries(&mut self) -> Vec<String> {
        let mut warnings = drop_unknown(&mut self.entries, "lock");
        for (i, o) in self.monitors.iter_mut().enumerate() {
            if let Some(entries) = &mut o.entries {
                warnings.extend(drop_unknown(entries, &format!("lock.monitors[{i}]")));
            }
        }
        warnings
    }

    pub fn validate(&self) -> anyhow::Result<()> {
        validate_inner(self).map_err(|e| anyhow!("lock: {e}"))?;
        let base = self.base();
        for (i, o) in self.monitors.iter().enumerate() {
            let at = format!("lock.monitors[{i}]");
            if bad_spec(&o.matcher) {
                bail!("{at}: match {:?} is not a valid monitor spec", o.matcher);
            }
            validate_view(&o.apply(&base)).map_err(|e| anyhow!("{at}: {e}"))?;
        }
        Ok(())
    }
}

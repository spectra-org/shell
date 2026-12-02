//! `[wallpaper]`: the config keys, their validation and the saved picks.

use std::collections::BTreeMap;
use std::path::{Component, Path, PathBuf};

use anyhow::{anyhow, bail};
use serde::{Deserialize, Serialize};
use spectra_core::model::{Fit, Mode};

/// `[wallpaper.rotation]`: a random wallpaper every few minutes.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Rotation {
    /// Rotate the wallpaper; a pick by hand restarts the timer.
    pub enable: bool,
    /// Minutes between changes, 1-1440.
    #[schemars(range(min = 1, max = 1440))]
    pub minutes: u64,
    /// A subfolder of `dir` to pick from; empty: all of `dir`. Never the
    /// current or a private one.
    pub folder: String,
}

impl Default for Rotation {
    fn default() -> Self {
        Self {
            enable: false,
            minutes: 30,
            folder: String::new(),
        }
    }
}

/// `[[wallpaper.monitors]]`: settings for one monitor.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct Override {
    /// The monitor: a role, a port or `desc:<start of description>`.
    #[serde(rename = "match")]
    pub matcher: String,
    pub fit: Option<Fit>,
}

/// `[wallpaper]`: the shell draws the wallpaper itself.
#[derive(Deserialize, Debug, Clone, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Off: no wallpaper is drawn.
    pub enable: bool,
    /// The wallpaper folder (picker, rotation, relative paths); `~/` is expanded.
    pub dir: String,
    pub fit: Fit,
    /// The wallpaper until the first pick (relative to `dir`, or absolute).
    /// Optional: a pick in the picker is remembered.
    pub default: Option<String>,
    /// Subfolders of `dir` hidden in the picker during a share and never
    /// used by rotation; one that does not exist is warned about. With
    /// `picker_choices` on, folders marked private in the picker add to
    /// these.
    pub private: Vec<String>,
    pub rotation: Rotation,
    /// A wallpaper per mode (`sharing`, `gaming`, `locked` or one of
    /// `[modes.<name>]`), relative to
    /// `dir` or absolute; `sharing` goes on every monitor during a share.
    /// With `picker_choices` on, "Sharing" in the picker is remembered and
    /// wins.
    pub modes: BTreeMap<Mode, String>,
    /// Per-monitor overrides.
    pub monitors: Vec<Override>,
    /// How long every monitor stays safe after the last share ends. Bridges an
    /// app's preview stream and the real share (Vesktop: off, then on again).
    pub share_linger_s: u64,
    /// A thumbnail cache for the picker strip; off: the strip decodes the
    /// pictures itself.
    pub thumbnails: bool,
    /// The picker's "Sharing" and "Private · <folder>" chips and the
    /// thumbnail badges, remembered in the state dir. Off: `modes` and
    /// `private` alone apply, and choices made in the picker before are set
    /// aside (kept, not used).
    pub picker_choices: bool,
    /// Wallpaper sets declared here; sets saved from the picker live in
    /// the state dir. A declared set wins over a saved one of the same name.
    pub sets: Vec<SetConfig>,
}

/// `[[wallpaper.sets]]`: one picture per monitor, switched together.
#[derive(Deserialize, Debug, Clone, PartialEq, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct SetConfig {
    /// The set's name (`spectra wallpaper set --set <name>`).
    pub name: String,
    /// Monitor -> picture (relative to `dir`, or absolute). The monitor is a
    /// position (`left-of-main`, `main`, `right-of-main`, `leftmost`,
    /// `rightmost`) or any monitor spec.
    pub pictures: BTreeMap<String, String>,
    /// Which picture drives the colours: a monitor (`left-of-main`,
    /// `main`, `right-of-main`, …) or `all` (all of them merged); unset:
    /// `[theme] wallpapers` decides.
    pub seed: Option<String>,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            enable: true,
            dir: "~/Pictures/Wallpapers".into(),
            fit: Fit::default(),
            default: None,
            private: Vec::new(),
            rotation: Rotation::default(),
            modes: BTreeMap::new(),
            monitors: Vec::new(),
            share_linger_s: 0,
            thumbnails: true,
            picker_choices: false,
            sets: Vec::new(),
        }
    }
}

/// Persisted user picks (runtime choices, 120): absolute paths keyed by
/// monitor name, the wallpaper per mode and the private folders chosen in
/// the picker.
#[derive(Serialize, Deserialize, Debug, Clone, Default, PartialEq, Eq, schemars::JsonSchema)]
#[serde(default)]
pub struct Picks {
    pub default: Option<String>,
    pub monitors: BTreeMap<String, String>,
    /// Absolute; beats `[wallpaper.modes]` for that mode.
    pub modes: BTreeMap<Mode, String>,
    /// Relative to `dir`; added to `private`.
    pub private: Vec<String>,
    /// Wallpaper sets saved from the picker or the CLI (128).
    pub sets: Vec<crate::sets::SavedSet>,
    /// The set applied last.
    pub set: Option<String>,
    /// What that set put on each monitor (connector -> path): a pick that
    /// differs marks the set changed.
    pub set_applied: BTreeMap<String, String>,
    /// The picks before a mode first held a set (`wallpaper.group`); they
    /// come back when none does.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub held_before: Option<crate::sets::HeldBefore>,
}

/// A relative subfolder: not absolute, no `..`.
pub(crate) fn plain_relative(p: &str) -> bool {
    let path = Path::new(p);
    !path.is_absolute() && path.components().all(|c| matches!(c, Component::Normal(_)))
}

fn validate_inner(cfg: &Config) -> anyhow::Result<()> {
    if !(1..=1440).contains(&cfg.rotation.minutes) {
        bail!(
            "rotation.minutes must be 1-1440, got {}",
            cfg.rotation.minutes
        );
    }
    if cfg.share_linger_s > 3600 {
        bail!("share_linger_s must be 0-3600, got {}", cfg.share_linger_s);
    }
    for p in &cfg.private {
        if p.is_empty() || !plain_relative(p) {
            bail!("private entry {p:?} must be a relative subfolder without ..");
        }
    }
    let f = &cfg.rotation.folder;
    if !f.is_empty() {
        if !plain_relative(f) {
            bail!("rotation.folder {f:?} must be relative without ..");
        }
        let fp = Path::new(f);
        if cfg.private.iter().any(|p| fp.starts_with(p)) {
            bail!("rotation.folder {f:?} is inside a private folder");
        }
    }
    for (i, s) in cfg.sets.iter().enumerate() {
        if s.name.trim().is_empty() {
            bail!("sets[{i}]: name is empty");
        }
        if cfg.sets[..i].iter().any(|o| o.name == s.name) {
            bail!("sets[{i}]: the name {:?} is used twice", s.name);
        }
        if s.pictures.is_empty() {
            bail!("sets[{i}] {:?}: no pictures", s.name);
        }
        if s.pictures.keys().any(|k| k.is_empty() || k == "desc:") {
            bail!("sets[{i}] {:?}: an empty monitor spec", s.name);
        }
        if s.seed.as_deref().is_some_and(|x| x.trim().is_empty()) {
            bail!("sets[{i}] {:?}: seed is empty", s.name);
        }
    }
    Ok(())
}

impl Config {
    pub fn validate(&self) -> anyhow::Result<()> {
        validate_inner(self).map_err(|e| anyhow!("wallpaper: {e}"))?;
        for (i, o) in self.monitors.iter().enumerate() {
            if o.matcher.is_empty() || o.matcher == "desc:" {
                bail!(
                    "wallpaper.monitors[{i}]: match {:?} is not a valid monitor spec",
                    o.matcher
                );
            }
        }
        Ok(())
    }

    /// `dir` with a leading `~` expanded to `$HOME`.
    pub fn dir_path(&self) -> PathBuf {
        if let Some(rest) = self.dir.strip_prefix('~')
            && let Ok(home) = std::env::var("HOME")
        {
            let rest = rest.trim_start_matches('/');
            return Path::new(&home).join(rest);
        }
        PathBuf::from(&self.dir)
    }

    /// The wallpaper per mode in use: the picker's choice (while
    /// `picker_choices` is on), else `modes`.
    pub fn mode_paths(&self, picks: &Picks) -> BTreeMap<Mode, PathBuf> {
        let mut out: BTreeMap<Mode, PathBuf> = self
            .modes
            .iter()
            .map(|(m, p)| (m.clone(), self.abs(p)))
            .collect();
        if !self.picker_choices {
            return out;
        }
        for (m, p) in &picks.modes {
            out.insert(m.clone(), PathBuf::from(p));
        }
        out
    }

    /// The private folders: `private`, then the picker's (while
    /// `picker_choices` is on).
    pub fn private_folders(&self, picks: &Picks) -> Vec<String> {
        let mut out = self.private.clone();
        if !self.picker_choices {
            return out;
        }
        for p in &picks.private {
            if !out.contains(p) {
                out.push(p.clone());
            }
        }
        out
    }

    /// A `private` entry naming no folder hides nothing, so it is warned
    /// about. Unjudged while `dir` itself is missing (a build sandbox).
    pub fn missing_private(&self) -> Vec<String> {
        let dir = self.dir_path();
        if !self.enable || !dir.is_dir() {
            return Vec::new();
        }
        self.private
            .iter()
            .filter(|p| !dir.join(p).is_dir())
            .map(|p| {
                format!(
                    "wallpaper.private: {p:?} is not a folder in {}; its pictures are not hidden during a share",
                    self.dir
                )
            })
            .collect()
    }

    /// Absolute paths as is; anything else relative to `dir`.
    pub fn abs(&self, p: &str) -> PathBuf {
        let path = Path::new(p);
        if path.is_absolute() {
            path.to_path_buf()
        } else {
            self.dir_path().join(path)
        }
    }
}

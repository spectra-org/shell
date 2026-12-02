//! Which pictures drive the colours: every monitor's wallpaper
//! (`[theme] wallpapers`, 122), or only the one on the monitor
//! `[theme] monitor` names. Held by the `theme.hold` setting (no preset sets it), and while any of them is the
//! sharing wallpaper: the safe wallpaper a share shows must not recolour the
//! desktop.

use std::collections::BTreeMap;

use spectra_core::model::{Mode, Monitor, Roles, WallpaperList, WallpaperMap};

use crate::{Wallpapers, Weight};

/// One monitor's picture in the colours.
#[derive(Clone, Debug, PartialEq)]
pub struct Shown {
    pub path: String,
    pub weight: f64,
    /// On the `[theme] monitor` one.
    pub main: bool,
}

/// The picker's preview: `path` on `monitor` (None: all).
#[derive(Clone, Debug, PartialEq)]
pub struct Preview {
    pub path: String,
    pub monitor: Option<String>,
}

#[derive(Default)]
pub struct Follow {
    /// A role or monitor spec: the main monitor.
    pub spec: String,
    pub how: Wallpapers,
    pub weight: Weight,
    /// Pictures never followed (the sharing wallpaper).
    pub hold_paths: Vec<String>,
    /// The sharing wallpaper the list names (the picker's choice).
    pub list_hold: Option<String>,
    pub map: WallpaperMap,
    pub monitors: Vec<Monitor>,
    pub roles: Roles,
    /// `theme.hold`: follow nothing (wallpaper changes recolour nothing).
    pub hold: bool,
    /// Picture path -> its cached thumbnail, when made.
    pub thumbs: BTreeMap<String, String>,
    /// The picker's preview (`follow_preview`).
    pub preview: Option<Preview>,
    /// Each wallpaper set's `seed` (128), by name.
    pub set_seeds: BTreeMap<String, Option<String>>,
    /// The seed of the set applied last while no monitor changed since.
    pub active_seed: Option<String>,
    /// The picker previews a whole set: connector -> picture, its seed.
    pub preview_set: Option<(BTreeMap<String, String>, Option<String>)>,
}

impl Follow {
    pub fn new(spec: &str, hold_paths: Vec<String>) -> Self {
        Self {
            spec: spec.into(),
            hold_paths,
            ..Self::default()
        }
    }

    pub fn set_list(&mut self, list: &WallpaperList) {
        self.list_hold = list.modes.get(&Mode::Sharing).cloned();
        self.thumbs = list
            .items
            .iter()
            .filter_map(|i| match &i.thumb {
                Some(t) if !t.is_empty() => Some((i.path.clone(), t.clone())),
                _ => None,
            })
            .collect();
        self.set_seeds = list
            .sets
            .iter()
            .map(|s| (s.name.clone(), s.seed.clone()))
            .collect();
        self.active_seed = list
            .set
            .as_ref()
            .filter(|a| a.changed.is_empty())
            .and_then(|a| self.set_seeds.get(&a.name).cloned().flatten());
    }

    /// The seed in force: the previewed set's, else the applied set's.
    fn seed(&self) -> Option<&str> {
        match &self.preview_set {
            Some((_, seed)) => seed.as_deref(),
            None => self.active_seed.as_deref(),
        }
    }

    /// `[theme] wallpapers`, unless a set's seed says: `all`, or one
    /// monitor's picture.
    pub fn how(&self) -> Wallpapers {
        match self.seed() {
            Some("all") => Wallpapers::All,
            Some(_) => Wallpapers::Main,
            None => self.how,
        }
    }

    /// The main monitor's spec: a set's seed naming one, else `[theme] monitor`.
    fn spec(&self) -> &str {
        match self.seed() {
            Some(s) if s != "all" => s,
            _ => &self.spec,
        }
    }

    /// Some set's seed is `all`: its pictures are merged, so histograms are
    /// made ahead even when `[theme] wallpapers` merges nothing.
    pub fn any_all(&self) -> bool {
        self.set_seeds.values().any(|s| s.as_deref() == Some("all"))
    }

    /// The picker previews set `name` (None: over), `paths` per connector.
    pub fn set_preview_set(&mut self, name: Option<&str>, paths: BTreeMap<String, String>) {
        self.preview_set = name.map(|n| (paths, self.set_seeds.get(n).cloned().flatten()));
    }

    pub fn previewing(&self) -> bool {
        self.preview.is_some() || self.preview_set.is_some()
    }

    /// The main monitor's name: the spec's monitor when it shows a picture
    /// (a role not assigned yet selects none), else the first monitor by
    /// name that does.
    fn main(&self) -> Option<&str> {
        self.monitors
            .iter()
            .filter(|m| self.roles.selects(self.spec(), m))
            .find(|m| self.applied(&m.name).is_some())
            .map(|m| m.name.as_str())
            .or_else(|| {
                self.map
                    .iter()
                    .find(|(_, v)| v.path.is_some())
                    .map(|(n, _)| n.as_str())
            })
    }

    fn applied(&self, monitor: &str) -> Option<&str> {
        self.map.get(monitor)?.path.as_deref()
    }

    /// What `monitor` shows now: the preview when it covers it.
    fn on(&self, monitor: &str) -> Option<&str> {
        if let Some(p) = self.preview_set.as_ref().and_then(|(m, _)| m.get(monitor)) {
            return Some(p);
        }
        match &self.preview {
            Some(p) if p.monitor.as_deref().is_none_or(|m| m == monitor) => Some(&p.path),
            _ => self.applied(monitor),
        }
    }

    /// The monitors that count, with their pixels: the connected ones (all
    /// in the map until the monitors are known).
    fn screens(&self) -> Vec<(&str, f64)> {
        if self.monitors.is_empty() {
            return self.map.keys().map(|n| (n.as_str(), 1.0)).collect();
        }
        self.monitors
            .iter()
            .map(|m| {
                let px = f64::from(m.width.max(0)) * f64::from(m.height.max(0));
                (m.name.as_str(), px)
            })
            .collect()
    }

    /// The pictures the colours should come from now; `None` while held or
    /// with none shown.
    pub fn desired(&self) -> Option<Vec<Shown>> {
        if self.hold {
            return None;
        }
        let main = self.main()?;
        let set: Vec<Shown> = if self.how() == Wallpapers::Main {
            vec![Shown {
                path: self.on(main)?.to_string(),
                weight: 1.0,
                main: true,
            }]
        } else {
            self.screens()
                .into_iter()
                .filter_map(|(name, px)| {
                    Some(Shown {
                        path: self.on(name)?.to_string(),
                        weight: match self.weight {
                            Weight::Equal => 1.0,
                            Weight::Area => px,
                        },
                        main: name == main,
                    })
                })
                .collect()
        };
        let held = set.iter().any(|s| {
            self.hold_paths.contains(&s.path) || self.list_hold.as_deref() == Some(s.path.as_str())
        });
        (!set.is_empty() && !held).then_some(set)
    }

    /// The picker previews `path` (None: over) on `monitor` (None: all).
    /// With `wallpapers = "main"` kept only when it covers that monitor
    /// (previewing another one changes nothing); else on any monitor that
    /// counts (an unknown one is no preview: the colours stay the applied
    /// pictures', not marked as a preview).
    pub fn set_preview(&mut self, path: Option<String>, monitor: Option<&str>) {
        let covers = if self.how() != Wallpapers::Main {
            monitor.is_none_or(|m| self.screens().iter().any(|(n, _)| *n == m))
        } else {
            match (monitor, self.main()) {
                (None, _) => true,
                (Some(m), Some(d)) => m == d,
                (Some(m), None) => self
                    .monitors
                    .iter()
                    .any(|x| x.name == m && self.roles.selects(self.spec(), x)),
            }
        };
        self.preview = path.filter(|_| covers).map(|path| Preview {
            path,
            monitor: monitor.map(String::from),
        });
    }

    /// What to decode for `path`: its thumbnail when there is one.
    pub fn source_for(&self, path: &str) -> String {
        self.thumbs
            .get(path)
            .cloned()
            .unwrap_or_else(|| path.into())
    }
}

#[cfg(test)]
mod tests;

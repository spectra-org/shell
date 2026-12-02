//! `scheme` as a path to a base16 YAML: absolute or `~/`.

use std::path::{Path, PathBuf};

use spectra_core::model::{ThemeInfo, ThemeMode};
use spectra_theme_file::scheme_yaml;

pub(crate) fn is_path(s: &str) -> bool {
    (s.starts_with('/') && s.len() > 1) || (s.starts_with("~/") && s.len() > 2)
}

/// The file `s` names, `~/` under `home`; `None` when it is a name.
pub(crate) fn expand(s: &str, home: Option<&Path>) -> Option<PathBuf> {
    if !is_path(s) {
        return None;
    }
    match s.strip_prefix("~/") {
        Some(rest) => Some(home?.join(rest)),
        None => Some(PathBuf::from(s)),
    }
}

pub(crate) fn home() -> Option<PathBuf> {
    std::env::var_os("HOME")
        .filter(|h| !h.is_empty())
        .map(PathBuf::from)
}

/// The scheme in the YAML at `s`, or why not.
pub(crate) fn load(s: &str, home: Option<&Path>) -> Result<scheme_yaml::Base16Scheme, String> {
    let path = expand(s, home).ok_or_else(|| format!("{s}: no HOME to expand ~"))?;
    let text = std::fs::read_to_string(&path).map_err(|e| format!("{}: {e}", path.display()))?;
    scheme_yaml::parse(&text).map_err(|e| format!("{}: {e}", path.display()))
}

pub(crate) fn info(s: &str, scheme: &scheme_yaml::Base16Scheme) -> ThemeInfo {
    ThemeInfo {
        scheme: s.into(),
        colours: scheme_yaml::roles(&scheme.base16, scheme.dark),
        mode: if scheme.dark {
            ThemeMode::Dark
        } else {
            ThemeMode::Light
        },
        source: None,
        preview: false,
    }
}

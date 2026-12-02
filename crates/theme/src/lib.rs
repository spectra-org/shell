//! Theme module: loads and checks the colour scheme, or
//! makes one from the wallpaper (`dynamic`), validates the look config and
//! publishes `ThemeChanged` and `LookChanged`.

pub mod feature;
pub use feature::ThemeFeature;

use std::collections::BTreeMap;
use std::path::Path;

use anyhow::{anyhow, bail};
use spectra_core::model::{
    PALETTE_ROLES, SHIPPED_SCHEME, SHIPPED_SCHEMES, THEME_ROLES, ThemeInfo, ThemeMode,
};

mod base16;
mod config;
pub mod dynamic;
mod run;
mod scheme_path;

use config::valid_name;
pub use config::{LookConfig, ModeChoice, Source, ThemeConfig, VariantChoice, Wallpapers, Weight};
pub use run::{Files, run, theme_file_json};

fn is_hex(v: &str) -> bool {
    v.len() == 7 && v.starts_with('#') && v[1..].bytes().all(|b| b.is_ascii_hexdigit())
}

/// Checks a scheme: every role present, every value `#rrggbb`; palette roles
/// (PALETTE_ROLES) are optional but must be `#rrggbb` when present. Other
/// keys are ignored. Hex is lower-cased.
fn check(raw: &BTreeMap<String, String>) -> anyhow::Result<BTreeMap<String, String>> {
    let mut out = BTreeMap::new();
    for role in THEME_ROLES {
        let Some(v) = raw.get(role) else {
            bail!("missing role {role}");
        };
        if !is_hex(v) {
            bail!("role {role}: {v:?} is not #rrggbb");
        }
        out.insert(role.to_string(), v.to_ascii_lowercase());
    }
    for role in PALETTE_ROLES {
        if let Some(v) = raw.get(role) {
            if !is_hex(v) {
                bail!("role {role}: {v:?} is not #rrggbb");
            }
            out.insert(role.to_string(), v.to_ascii_lowercase());
        }
    }
    Ok(out)
}

fn load_user(path: &Path) -> anyhow::Result<(BTreeMap<String, String>, ThemeMode)> {
    let text = std::fs::read_to_string(path).map_err(|e| anyhow!("{}: {e}", path.display()))?;
    parse_scheme(&text).map_err(|e| anyhow!("{}: {e}", path.display()))
}

/// A scheme file's roles and its mode (`"mode": "light"` or `"dark"`; dark
/// when absent).
fn parse_scheme(text: &str) -> anyhow::Result<(BTreeMap<String, String>, ThemeMode)> {
    let raw: BTreeMap<String, serde_json::Value> = serde_json::from_str(text)?;
    let mode = match raw.get("mode").map(|m| (m, m.as_str())) {
        None | Some((_, Some("dark"))) => ThemeMode::Dark,
        Some((_, Some("light"))) => ThemeMode::Light,
        Some((m, _)) => bail!("mode: {m} is not \"light\" or \"dark\""),
    };
    // Extra keys may hold anything; only roles are looked at.
    let strs = raw
        .into_iter()
        .filter_map(|(k, v)| match v {
            serde_json::Value::String(s) => Some((k, s)),
            _ if THEME_ROLES.contains(&k.as_str()) || PALETTE_ROLES.contains(&k.as_str()) => {
                Some((k, "<not a string>".into()))
            }
            _ => None,
        })
        .collect();
    Ok((check(&strs)?, mode))
}

/// The scheme `name`: a user file wins over a shipped name; an absolute or
/// `~/` path is a base16 YAML. Returns the scheme actually used and, when it
/// fell back to the default, why.
pub fn resolve(name: &str, user_dir: Option<&Path>) -> (ThemeInfo, Option<String>) {
    resolve_with_home(name, user_dir, scheme_path::home().as_deref())
}

pub(crate) fn resolve_with_home(
    name: &str,
    user_dir: Option<&Path>,
    home: Option<&Path>,
) -> (ThemeInfo, Option<String>) {
    if scheme_path::is_path(name) {
        return match scheme_path::load(name, home) {
            Ok(s) => (scheme_path::info(name, &s), None),
            Err(e) => (
                ThemeInfo::default(),
                Some(format!("theme: {e}; using {SHIPPED_SCHEME}")),
            ),
        };
    }
    if !valid_name(name) {
        return (
            ThemeInfo::default(),
            Some(format!(
                "theme: scheme {name:?} is not a valid name; using {SHIPPED_SCHEME}"
            )),
        );
    }
    if let Some(dir) = user_dir {
        let path = dir.join(format!("{name}.json"));
        if path.exists() {
            return match load_user(&path) {
                Ok((colours, mode)) => (
                    ThemeInfo {
                        scheme: name.into(),
                        colours,
                        mode,
                        source: None,
                        preview: false,
                    },
                    None,
                ),
                Err(e) => (
                    ThemeInfo::default(),
                    Some(format!("theme: {e}; using {SHIPPED_SCHEME}")),
                ),
            };
        }
    }
    if let Some((_, json)) = SHIPPED_SCHEMES.iter().find(|(n, _)| *n == name) {
        let (colours, mode) = parse_scheme(json).expect("shipped scheme parses");
        let info = ThemeInfo {
            scheme: name.into(),
            colours,
            mode,
            source: None,
            preview: false,
        };
        (info, None)
    } else {
        (
            ThemeInfo::default(),
            Some(format!("theme: no scheme {name:?}; using {SHIPPED_SCHEME}")),
        )
    }
}

#[cfg(test)]
mod tests;

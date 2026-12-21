//! Where plugin folders come from: `[plugins.<name>] src`, else
//! `<config dir>/plugins/<name>`; a folder there with a `plugin.toml` that
//! the config doesn't name is a plugin too (its defaults: enabled, no
//! settings), so dropping a folder in and placing it is enough.

use std::path::{Path, PathBuf};

use crate::config::{PluginEntry, Plugins};

/// `src` as given: `~/` is the home, a relative path is from the config's folder.
fn resolve(src: &str, config_dir: &Path) -> PathBuf {
    if let Some(rest) = src.strip_prefix("~/")
        && let Some(home) = std::env::var_os("HOME")
    {
        return PathBuf::from(home).join(rest);
    }
    config_dir.join(src)
}

/// Fills every entry's `src` (absolute) and adds the unnamed folders of
/// `<config_dir>/plugins`; returns a warning per folder it skipped.
pub fn discover(plugins: &mut Plugins, config_dir: &Path) -> Vec<String> {
    let dir = config_dir.join("plugins");
    for (name, e) in plugins.iter_mut() {
        let src = match &e.src {
            Some(s) => resolve(s, config_dir),
            None => dir.join(name),
        };
        e.src = Some(src.display().to_string());
    }
    let mut warnings = Vec::new();
    let Ok(rd) = std::fs::read_dir(&dir) else {
        return warnings;
    };
    let mut found: Vec<_> = rd
        .flatten()
        .filter(|e| e.path().join("plugin.toml").is_file())
        .map(|e| e.file_name().to_string_lossy().into_owned())
        .collect();
    found.sort();
    for name in found {
        if plugins.contains_key(&name) {
            continue;
        }
        if !spectra_core::model::valid_plugin_name(&name) {
            warnings.push(format!(
                "plugins: folder {name:?} left out (letters, digits, - and _ only)"
            ));
            continue;
        }
        let src = dir.join(&name).display().to_string();
        plugins.insert(
            name,
            PluginEntry {
                src: Some(src),
                ..Default::default()
            },
        );
    }
    warnings
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_folders_and_resolves_src() {
        let d = tempfile::tempdir().unwrap();
        let pd = d.path().join("plugins");
        for n in ["ws-windows", "named", "no manifest", "bad name"] {
            std::fs::create_dir_all(pd.join(n)).unwrap();
        }
        std::fs::write(pd.join("ws-windows/plugin.toml"), "").unwrap();
        std::fs::write(pd.join("named/plugin.toml"), "").unwrap();
        std::fs::write(pd.join("bad name/plugin.toml"), "").unwrap();
        let mut p: Plugins = toml::from_str(
            "[named]\nenable = false\n[rel]\nsrc = \"mine/rel\"\n[abs]\nsrc = \"/nix/store/x-abs\"\n",
        )
        .unwrap();
        let w = discover(&mut p, d.path());
        assert_eq!(
            w,
            ["plugins: folder \"bad name\" left out (letters, digits, - and _ only)"]
        );
        let src = |n: &str| p[n].src.clone().unwrap();
        assert_eq!(
            src("ws-windows"),
            pd.join("ws-windows").display().to_string()
        );
        assert!(p["ws-windows"].enable);
        assert!(!p["named"].enable, "the config's entry stays");
        assert_eq!(src("named"), pd.join("named").display().to_string());
        assert_eq!(src("rel"), d.path().join("mine/rel").display().to_string());
        assert_eq!(src("abs"), "/nix/store/x-abs");
        assert!(!p.contains_key("no manifest"));
        assert!(discover(&mut Plugins::new(), &d.path().join("none")).is_empty());
    }
}

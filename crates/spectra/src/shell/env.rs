//! The environment `spectra shell` gives its qs (148): what makes each
//! layer window's GPU context cheaper. Only qs gets it, never the daemon;
//! `SPECTRA_SHELL_ENV` names what was added, so the apps the shell starts
//! get those unset again (shell/core/SessionEnv).

use std::path::Path;

use serde::Deserialize;

/// Lists the variables this module added to qs's environment.
pub const MARKER: &str = "SPECTRA_SHELL_ENV";

/// `[shell]`: how the shell's Quickshell process renders.
#[derive(Default, Deserialize, serde::Serialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct ShellConfig {
    /// The graphics API the shell draws with. Applies when the shell
    /// starts. Under Vulkan check the lock screen, the screenshot area
    /// picker and the share picker's previews.
    pub renderer: Renderer,
}

/// The graphics API Qt Quick renders with.
#[derive(
    Deserialize, serde::Serialize, Debug, Clone, Copy, Default, PartialEq, Eq, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Renderer {
    /// OpenGL.
    #[default]
    Gl,
    /// Vulkan: about a quarter less memory, one thread per window instead
    /// of seven (measured on AMD; untested on NVIDIA).
    Vulkan,
}

/// The variables for qs, each only when the user has not set it: Mesa's GL
/// thread (two more threads per window, a help only for CPU-bound GL
/// submitters, not small Quick scenes) off, and the Vulkan backend when
/// chosen. Ends with the `MARKER` entry naming them.
pub fn qs_env(renderer: Renderer, is_set: impl Fn(&str) -> bool) -> Vec<(String, String)> {
    let mut wanted = vec![("mesa_glthread", "false")];
    if renderer == Renderer::Vulkan {
        wanted.push(("QSG_RHI_BACKEND", "vulkan"));
    }
    let mut out: Vec<(String, String)> = wanted
        .into_iter()
        .filter(|(k, _)| !is_set(k))
        .map(|(k, v)| (k.to_owned(), v.to_owned()))
        .collect();
    let names: Vec<_> = out.iter().map(|(k, _)| k.clone()).collect();
    out.push((MARKER.to_owned(), names.join(",")));
    out
}

/// `[shell] renderer` from the config file, read at every qs start; the
/// default when the file is missing or broken (the daemon reports that).
pub fn renderer(config: Option<&Path>) -> Renderer {
    #[derive(Deserialize, Default)]
    struct Only {
        #[serde(default)]
        shell: ShellConfig,
    }
    config
        .and_then(|p| std::fs::read_to_string(p).ok())
        .and_then(|t| toml::from_str::<Only>(&t).ok())
        .unwrap_or_default()
        .shell
        .renderer
}

/// `QML_IMPORT_PATH` for qs: the plugin api's folder (`import Spectra` in a
/// QML plugin, 184), the contracts' (`import Spectra.Contracts` in a QML
/// node, 196) and the design's (`import Spectra.Design` in a node's
/// popout, 197) before whatever the user set.
pub fn import_path(shell_dir: &Path, existing: Option<&std::ffi::OsStr>) -> std::ffi::OsString {
    let mut p = shell_dir.join("modules/plugins/import").into_os_string();
    p.push(":");
    p.push(shell_dir.join("contracts/import"));
    p.push(":");
    p.push(shell_dir.join("designs/import"));
    if let Some(e) = existing.filter(|e| !e.is_empty()) {
        p.push(":");
        p.push(e);
    }
    p
}
#[cfg(test)]
mod tests {
    use super::*;

    fn names(v: &[(String, String)]) -> Vec<&str> {
        v.iter().map(|(k, _)| k.as_str()).collect()
    }

    #[test]
    fn gl_turns_glthread_off_only() {
        let env = qs_env(Renderer::Gl, |_| false);
        assert_eq!(names(&env), ["mesa_glthread", MARKER]);
        assert_eq!(env[0].1, "false");
        assert_eq!(env[1].1, "mesa_glthread");
    }

    #[test]
    fn vulkan_sets_the_backend() {
        let env = qs_env(Renderer::Vulkan, |_| false);
        assert_eq!(names(&env), ["mesa_glthread", "QSG_RHI_BACKEND", MARKER]);
        assert_eq!(env[1].1, "vulkan");
        assert_eq!(env[2].1, "mesa_glthread,QSG_RHI_BACKEND");
    }

    #[test]
    fn a_users_own_value_wins() {
        let env = qs_env(Renderer::Vulkan, |k| k == "mesa_glthread");
        assert_eq!(names(&env), ["QSG_RHI_BACKEND", MARKER]);
        assert_eq!(env[1].1, "QSG_RHI_BACKEND");
    }

    #[test]
    fn renderer_from_the_file() {
        let dir = std::env::temp_dir().join(format!("spectra-shell-env-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let f = dir.join("config.toml");
        std::fs::write(&f, "[bar]\nentries = []\n[shell]\nrenderer = \"vulkan\"\n").unwrap();
        assert_eq!(renderer(Some(&f)), Renderer::Vulkan);
        std::fs::write(&f, "[shell]\nrenderer = \"metal\"\n").unwrap();
        assert_eq!(renderer(Some(&f)), Renderer::Gl);
        assert_eq!(renderer(Some(&dir.join("missing.toml"))), Renderer::Gl);
        assert_eq!(renderer(None), Renderer::Gl);
        std::fs::remove_dir_all(&dir).unwrap();
    }
    #[test]
    fn the_plugin_api_comes_first() {
        let d = Path::new("/s/shell");
        assert_eq!(
            import_path(d, None),
            "/s/shell/modules/plugins/import:/s/shell/contracts/import:/s/shell/designs/import"
        );
        assert_eq!(
            import_path(d, Some("".as_ref())),
            "/s/shell/modules/plugins/import:/s/shell/contracts/import:/s/shell/designs/import"
        );
        assert_eq!(
            import_path(d, Some("/x".as_ref())),
            "/s/shell/modules/plugins/import:/s/shell/contracts/import:/s/shell/designs/import:/x"
        );
    }
}

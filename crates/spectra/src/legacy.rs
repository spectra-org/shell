//! Data from before the rename lcars -> spectra. The daemon only points
//! at old folders it finds; it never moves or reads them.

use std::path::{Path, PathBuf};

/// The project's old name.
const OLD: &str = "lcars";
const NEW: &str = "spectra";

/// One log line per old folder that is still in use instead of the new one:
/// the config folder when `config_file` is missing but `<config_base>/lcars/config.toml`
/// exists, the state folder when `<state_base>/lcars` exists and the new one
/// holds nothing but `shell.log` (written before the daemon starts).
/// `home` shortens paths to `~/...`.
pub fn hints(
    config_file: &Path,
    config_base: &Path,
    state_base: &Path,
    home: Option<&Path>,
) -> Vec<String> {
    let mut out = Vec::new();
    let old = config_base.join(OLD);
    if !config_file.exists() && old.join("config.toml").is_file() {
        out.push(hint(&old, &config_base.join(NEW), home));
    }
    let (old, new) = (state_base.join(OLD), state_base.join(NEW));
    if old.is_dir() && !in_use(&new) {
        out.push(hint(&old, &new, home));
    }
    out
}

/// [`hints`] for this process's environment, printed to stderr.
pub fn log_hints() {
    let home = std::env::var_os("HOME").map(PathBuf::from);
    let base = |var: &str, fallback: &str| match std::env::var_os(var) {
        Some(x) if !x.is_empty() => Some(PathBuf::from(x)),
        _ => home.as_ref().map(|h| h.join(fallback)),
    };
    let (Some(config_file), Some(config_base), Some(state_base)) = (
        crate::config::path(),
        base("XDG_CONFIG_HOME", ".config"),
        base("XDG_STATE_HOME", ".local/state"),
    ) else {
        return;
    };
    for line in hints(&config_file, &config_base, &state_base, home.as_deref()) {
        eprintln!("spectra: {line}");
    }
}

/// Whether the new state folder holds anything besides `shell.log`.
fn in_use(dir: &Path) -> bool {
    std::fs::read_dir(dir)
        .map(|mut it| it.any(|e| e.is_ok_and(|e| e.file_name() != "shell.log")))
        .unwrap_or(false)
}

fn hint(old: &Path, new: &Path, home: Option<&Path>) -> String {
    let (o, n) = (short(old, home), short(new, home));
    if new.exists() {
        format!("found {o} from before the rename; move its contents: mv {o}/* {n}/")
    } else {
        format!("found {o} from before the rename; move it: mv {o} {n}")
    }
}

/// `~/rest` for paths under `home`.
fn short(p: &Path, home: Option<&Path>) -> String {
    match home.and_then(|h| p.strip_prefix(h).ok()) {
        Some(rest) => format!("~/{}", rest.display()),
        None => p.display().to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Fixture {
        _dir: tempfile::TempDir,
        home: PathBuf,
        config: PathBuf,
        state: PathBuf,
    }

    fn fixture() -> Fixture {
        let dir = tempfile::tempdir().unwrap();
        let home = dir.path().to_path_buf();
        let config = home.join(".config");
        let state = home.join(".local/state");
        std::fs::create_dir_all(&config).unwrap();
        std::fs::create_dir_all(&state).unwrap();
        Fixture {
            _dir: dir,
            home,
            config,
            state,
        }
    }

    fn run(f: &Fixture) -> Vec<String> {
        hints(
            &f.config.join("spectra/config.toml"),
            &f.config,
            &f.state,
            Some(&f.home),
        )
    }

    #[test]
    fn nothing_old_gives_no_hint() {
        assert!(run(&fixture()).is_empty());
    }

    #[test]
    fn old_config_without_new_one_is_pointed_at() {
        let f = fixture();
        std::fs::create_dir_all(f.config.join("lcars")).unwrap();
        std::fs::write(f.config.join("lcars/config.toml"), "").unwrap();
        assert_eq!(
            run(&f),
            vec![
                "found ~/.config/lcars from before the rename; move it: mv ~/.config/lcars ~/.config/spectra"
            ]
        );
    }

    #[test]
    fn old_config_is_ignored_once_the_new_one_exists() {
        let f = fixture();
        std::fs::create_dir_all(f.config.join("lcars")).unwrap();
        std::fs::write(f.config.join("lcars/config.toml"), "").unwrap();
        std::fs::create_dir_all(f.config.join("spectra")).unwrap();
        std::fs::write(f.config.join("spectra/config.toml"), "").unwrap();
        assert!(run(&f).is_empty());
    }

    #[test]
    fn old_folder_without_a_config_file_is_ignored() {
        let f = fixture();
        std::fs::create_dir_all(f.config.join("lcars/schemes")).unwrap();
        assert!(run(&f).is_empty());
    }

    #[test]
    fn old_config_with_an_existing_new_folder_moves_the_contents() {
        let f = fixture();
        std::fs::create_dir_all(f.config.join("lcars")).unwrap();
        std::fs::write(f.config.join("lcars/config.toml"), "").unwrap();
        std::fs::create_dir_all(f.config.join("spectra/schemes")).unwrap();
        assert_eq!(
            run(&f),
            vec![
                "found ~/.config/lcars from before the rename; move its contents: mv ~/.config/lcars/* ~/.config/spectra/"
            ]
        );
    }

    #[test]
    fn old_state_without_new_one_is_pointed_at() {
        let f = fixture();
        std::fs::create_dir_all(f.state.join("lcars")).unwrap();
        std::fs::write(f.state.join("lcars/games.json"), "{}").unwrap();
        assert_eq!(
            run(&f),
            vec![
                "found ~/.local/state/lcars from before the rename; move it: mv ~/.local/state/lcars ~/.local/state/spectra"
            ]
        );
    }

    #[test]
    fn new_state_with_only_the_shell_log_still_gets_the_hint() {
        let f = fixture();
        std::fs::create_dir_all(f.state.join("lcars")).unwrap();
        std::fs::create_dir_all(f.state.join("spectra")).unwrap();
        std::fs::write(f.state.join("spectra/shell.log"), "").unwrap();
        assert_eq!(
            run(&f),
            vec![
                "found ~/.local/state/lcars from before the rename; move its contents: mv ~/.local/state/lcars/* ~/.local/state/spectra/"
            ]
        );
    }

    #[test]
    fn new_state_in_use_silences_the_hint() {
        let f = fixture();
        std::fs::create_dir_all(f.state.join("lcars")).unwrap();
        std::fs::create_dir_all(f.state.join("spectra")).unwrap();
        std::fs::write(f.state.join("spectra/dnd.json"), "{}").unwrap();
        assert!(run(&f).is_empty());
    }

    #[test]
    fn paths_outside_home_stay_absolute() {
        let f = fixture();
        std::fs::create_dir_all(f.state.join("lcars")).unwrap();
        let out = hints(
            &f.config.join("spectra/config.toml"),
            &f.config,
            &f.state,
            None,
        );
        let old = f.state.join("lcars");
        let new = f.state.join("spectra");
        assert_eq!(
            out,
            vec![format!(
                "found {} from before the rename; move it: mv {} {}",
                old.display(),
                old.display(),
                new.display()
            )]
        );
    }
}

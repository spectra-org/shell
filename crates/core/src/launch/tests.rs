use super::*;
use std::os::unix::fs::PermissionsExt;

fn argv(a: &[&str]) -> Vec<String> {
    a.iter().map(|s| s.to_string()).collect()
}

#[test]
fn unit_name_follows_the_xdg_scheme() {
    assert_eq!(
        unit_name("firefox", 0xab),
        "app-spectra-firefox-000000ab.scope"
    );
    assert_eq!(
        unit_name("org.gnome.Nautilus.desktop", 1),
        "app-spectra-org.gnome.Nautilus-00000001.scope"
    );
}

#[test]
fn unit_name_escapes_what_systemd_or_the_scheme_would_misread() {
    // `-` separates the scheme's fields; `/` and spaces are not allowed.
    assert_eq!(
        unit_name("zen-beta", 2),
        "app-spectra-zen\\x2dbeta-00000002.scope"
    );
    assert_eq!(
        unit_name("a b/c", 3),
        "app-spectra-a\\x20b\\x2fc-00000003.scope"
    );
    assert_eq!(unit_name("", 4), "app-spectra-app-00000004.scope");
    // Unit names are at most 255 bytes.
    assert!(unit_name(&"-".repeat(500), 5).len() <= 255);
}

#[test]
fn scoped_argv_runs_the_app_through_systemd_run() {
    assert_eq!(
        scoped_argv(
            "app-spectra-x-00000001.scope",
            Path::new("/run/m"),
            &argv(&["zen", "--new-window"])
        ),
        argv(&[
            "systemd-run",
            "--user",
            "--scope",
            "--slice=app.slice",
            "--unit=app-spectra-x-00000001.scope",
            "--collect",
            "--quiet",
            "--",
            "sh",
            "-c",
            "rm -f \"$0\"; exec \"$@\"",
            "/run/m",
            "zen",
            "--new-window",
        ])
    );
}

fn exe(path: &Path, body: &str) {
    std::fs::write(path, body).unwrap();
    std::fs::set_permissions(path, std::fs::Permissions::from_mode(0o755)).unwrap();
}

#[test]
fn probe_needs_systemd_run_and_the_user_manager() {
    let dir = tempfile::tempdir().unwrap();
    let bin = dir.path().join("bin");
    let run = dir.path().join("run");
    std::fs::create_dir_all(&bin).unwrap();
    std::fs::create_dir_all(run.join("systemd")).unwrap();
    let path = std::ffi::OsString::from(format!("/nonexistent:{}", bin.display()));
    // Neither.
    assert!(!probe(Some(&path), Some(&run)));
    // systemd-run, but no user manager.
    let exe_path = bin.join("systemd-run");
    exe(&exe_path, "#!/bin/sh\n");
    assert!(!probe(Some(&path), Some(&run)));
    // Both (the manager's private socket; any file stands in for it).
    std::fs::write(run.join("systemd/private"), "").unwrap();
    assert!(probe(Some(&path), Some(&run)));
    // No runtime dir or no PATH: no scope.
    assert!(!probe(Some(&path), None));
    assert!(!probe(None, Some(&run)));
    // Not executable.
    std::fs::set_permissions(&exe_path, std::fs::Permissions::from_mode(0o644)).unwrap();
    assert!(!probe(Some(&path), Some(&run)));
}

/// A fake systemd-run in `dir`/bin (logs its argv to `dir`/sr.log), and an
/// app that appends a line to `dir`/runs per run.
fn rig(dir: &Path, fake: &str) -> Launch {
    let bin = dir.join("bin");
    std::fs::create_dir_all(&bin).unwrap();
    exe(&bin.join("systemd-run"), fake);
    let path = format!(
        "{}:{}",
        bin.display(),
        std::env::var("PATH").unwrap_or_default()
    );
    Launch {
        name: "app".into(),
        argv: argv(&[
            "sh",
            "-c",
            "echo ran >>\"$1\"",
            "sh",
            &dir.join("runs").to_string_lossy(),
        ]),
        cwd: None,
        env: [("PATH".to_string(), Some(path))].into(),
    }
}

fn runs(dir: &Path) -> usize {
    std::fs::read_to_string(dir.join("runs"))
        .unwrap_or_default()
        .lines()
        .count()
}

fn markers(dir: &Path) -> usize {
    std::fs::read_dir(dir)
        .unwrap()
        .filter(|e| {
            e.as_ref()
                .unwrap()
                .file_name()
                .to_string_lossy()
                .starts_with(".spectra-launch-")
        })
        .count()
}

/// Logs its argv, drops the options up to `--` and execs the rest, as
/// `systemd-run --scope` does once the scope is made.
const WORKING: &str = "#!/bin/sh\necho \"$@\" >\"$(dirname \"$0\")/../sr.log\"\nwhile [ \"$1\" != -- ]; do shift; done; shift\nexec \"$@\"\n";

#[test]
fn run_goes_through_the_scope() {
    let dir = tempfile::tempdir().unwrap();
    let l = rig(dir.path(), WORKING);
    let st = run_with(&l, Some((dir.path(), 9))).unwrap();
    assert!(st.success());
    assert_eq!(runs(dir.path()), 1);
    assert_eq!(markers(dir.path()), 0);
    let log = std::fs::read_to_string(dir.path().join("sr.log")).unwrap();
    assert!(
        log.starts_with("--user --scope --slice=app.slice --unit=app-spectra-app-00000009.scope")
    );
}

#[test]
fn a_failing_systemd_run_starts_the_app_directly() {
    let dir = tempfile::tempdir().unwrap();
    // Fails before the app runs (no user manager on its bus).
    let l = rig(
        dir.path(),
        "#!/bin/sh\necho 'Failed to connect to bus' >&2\nexit 1\n",
    );
    let st = run_with(&l, Some((dir.path(), 10))).unwrap();
    assert!(st.success());
    assert_eq!(runs(dir.path()), 1);
    assert_eq!(markers(dir.path()), 0);
}

#[test]
fn an_app_failing_in_its_scope_is_not_started_again() {
    let dir = tempfile::tempdir().unwrap();
    let mut l = rig(dir.path(), WORKING);
    l.argv[2] = "echo ran >>\"$1\"; exit 3".into();
    let st = run_with(&l, Some((dir.path(), 11))).unwrap();
    assert_eq!(st.code(), Some(3));
    assert_eq!(runs(dir.path()), 1);
}

#[test]
fn without_systemd_the_app_runs_directly() {
    let dir = tempfile::tempdir().unwrap();
    let l = rig(dir.path(), "#!/bin/sh\nexit 99\n");
    assert!(run_with(&l, None).unwrap().success());
    assert_eq!(runs(dir.path()), 1);
    assert!(!dir.path().join("sr.log").exists());
}

#[test]
fn run_sets_cwd_and_env_and_unsets_null() {
    let dir = tempfile::tempdir().unwrap();
    let out = dir.path().join("out");
    let l = Launch {
        name: "probe".into(),
        argv: argv(&[
            "sh",
            "-c",
            "printf '%s|%s|%s' \"$PWD\" \"$SPECTRA_T_SET\" \"${SPECTRA_T_GONE-unset}\" >\"$1\"",
            "sh",
            &out.to_string_lossy(),
        ]),
        cwd: Some(dir.path().to_path_buf()),
        env: [
            ("SPECTRA_T_SET".to_string(), Some("yes".to_string())),
            ("SPECTRA_T_GONE".to_string(), None),
        ]
        .into(),
    };
    assert!(run_with(&l, None).unwrap().success());
    let got = std::fs::read_to_string(&out).unwrap();
    let pwd = std::fs::canonicalize(dir.path()).unwrap();
    assert_eq!(got, format!("{}|yes|unset", pwd.display()));
}

#[test]
fn run_puts_the_app_in_its_own_process_group() {
    let l = Launch {
        name: "pg".into(),
        argv: argv(&[
            "sh",
            "-c",
            "set -- $(cat /proc/$$/stat); [ \"$5\" = \"$$\" ]",
        ]),
        ..Launch::default()
    };
    assert!(run_with(&l, None).unwrap().success());
}

#[test]
fn empty_argv_is_an_error() {
    let l = Launch::default();
    assert!(run_with(&l, None).is_err());
    assert!(start(&l).is_err());
}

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
            "zen",
            "--new-window",
        ])
    );
}

#[test]
fn final_argv_is_unchanged_without_systemd() {
    let a = argv(&["zen"]);
    assert_eq!(final_argv("zen", &a, false, 7), a);
    assert_eq!(
        final_argv("zen", &a, true, 7),
        scoped_argv("app-spectra-zen-00000007.scope", &a)
    );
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
    let exe = bin.join("systemd-run");
    std::fs::write(&exe, "#!/bin/sh\n").unwrap();
    std::fs::set_permissions(&exe, std::fs::Permissions::from_mode(0o755)).unwrap();
    assert!(!probe(Some(&path), Some(&run)));
    // Both (the manager's private socket; any file stands in for it).
    std::fs::write(run.join("systemd/private"), "").unwrap();
    assert!(probe(Some(&path), Some(&run)));
    // No runtime dir or no PATH: no scope.
    assert!(!probe(Some(&path), None));
    assert!(!probe(None, Some(&run)));
    // Not executable.
    std::fs::set_permissions(&exe, std::fs::Permissions::from_mode(0o644)).unwrap();
    assert!(!probe(Some(&path), Some(&run)));
}

#[test]
fn spawn_sets_cwd_and_env_and_unsets_null() {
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
    let mut child = command(&l, false, 1).unwrap().spawn().unwrap();
    assert!(child.wait().unwrap().success());
    let got = std::fs::read_to_string(&out).unwrap();
    let pwd = std::fs::canonicalize(dir.path()).unwrap();
    assert_eq!(got, format!("{}|yes|unset", pwd.display()));
}

#[test]
fn spawn_puts_the_app_in_its_own_process_group() {
    let l = Launch {
        name: "pg".into(),
        argv: argv(&[
            "sh",
            "-c",
            "set -- $(cat /proc/$$/stat); [ \"$5\" = \"$$\" ]",
        ]),
        cwd: None,
        env: Default::default(),
    };
    let mut child = command(&l, false, 1).unwrap().spawn().unwrap();
    assert!(child.wait().unwrap().success());
}

#[test]
fn empty_argv_is_an_error() {
    let l = Launch {
        name: "x".into(),
        argv: vec![],
        cwd: None,
        env: Default::default(),
    };
    assert!(command(&l, true, 1).is_err());
    assert!(command(&l, false, 1).is_err());
}

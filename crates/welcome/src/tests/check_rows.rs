use std::time::Duration;

use spectra_core::model::{CheckStatus, WelcomeCheck};

use super::fakes::{FakeBus, FakeProcs, LIMIT, deps_with, healthy};
use crate::Extra;
use crate::checks::bus::Keyring;
use crate::checks::{Context, run};

fn cx() -> Context {
    Context {
        notifications: true,
        polkit: Some(true),
    }
}

fn find<'a>(cs: &'a [WelcomeCheck], id: &str) -> &'a WelcomeCheck {
    cs.iter()
        .find(|c| c.id == id)
        .unwrap_or_else(|| panic!("{id}: {cs:?}"))
}

#[spectra_core::rt::test]
async fn a_healthy_session_passes_with_no_fix_lines() {
    let (_, d) = healthy();
    let cs = run(&d, &cx(), &[], LIMIT).await;
    assert!(
        cs.iter()
            .all(|c| c.status == CheckStatus::Ok && c.fix.is_none()),
        "{cs:?}"
    );
    assert_eq!(find(&cs, "secrets").detail, "GNOME Keyring");
    assert_eq!(find(&cs, "portal").detail, "starts on demand");
}

#[spectra_core::rt::test]
async fn another_notification_server_and_polkit_agent() {
    let procs = FakeProcs {
        names: [
            (55, "mako".to_string()),
            (56, "hyprpolkitagent".to_string()),
        ]
        .into(),
        ..Default::default()
    };
    let bus = FakeBus {
        owners: [("org.freedesktop.Notifications".to_string(), 55)].into(),
        ..Default::default()
    };
    let cs = run(&deps_with(bus, procs), &cx(), &[], LIMIT).await;
    let n = find(&cs, "notifications");
    assert_eq!(n.status, CheckStatus::Fail);
    assert!(n.detail.contains("mako") && n.fix.is_some());
    let p = find(&cs, "polkit");
    assert_eq!(p.status, CheckStatus::Fail);
    assert!(p.detail.contains("hyprpolkitagent"));
}

#[spectra_core::rt::test]
async fn no_secrets_no_portals_and_a_scope() {
    let procs = FakeProcs {
        unit: Some("app-hyprland-spectra-1.scope".into()),
        ..Default::default()
    };
    let cs = run(&deps_with(FakeBus::default(), procs), &cx(), &[], LIMIT).await;
    assert_eq!(find(&cs, "secrets").status, CheckStatus::Fail);
    assert!(cs.iter().all(|c| c.id != "keyring"));
    assert_eq!(find(&cs, "portal").status, CheckStatus::Fail);
    assert_eq!(find(&cs, "portal-hyprland").status, CheckStatus::Fail);
    let s = find(&cs, "session");
    assert_eq!(s.status, CheckStatus::Warn);
    assert!(s.detail.contains(".scope"));
}

fn secrets_by(comm: &str, keyring: Keyring) -> Vec<WelcomeCheck> {
    let bus = FakeBus {
        owners: [("org.freedesktop.secrets".to_string(), 7)].into(),
        keyring,
        ..Default::default()
    };
    let procs = FakeProcs {
        names: [(7, comm.to_string())].into(),
        ..Default::default()
    };
    let d = deps_with(bus, procs);
    spectra_core::rt::block_on(run(&d, &cx(), &[], LIMIT))
}

fn no_gnome_line(cs: &[WelcomeCheck]) {
    for c in cs {
        let all = format!("{} {} {:?}", c.label, c.detail, c.fix);
        assert!(!all.contains("Gnome") && !all.contains("gnome"), "{c:?}");
    }
}

#[test]
fn the_provider_is_named_by_its_owner() {
    let cs = secrets_by("gnome-keyring-d", Keyring::Unlocked);
    assert_eq!(find(&cs, "secrets").detail, "GNOME Keyring");
    assert_eq!(find(&cs, "keyring").status, CheckStatus::Ok);
    let cs = secrets_by("keepassxc", Keyring::Unlocked);
    assert_eq!(find(&cs, "secrets").detail, "KeePassXC");
    let cs = secrets_by("kwalletd6", Keyring::Unlocked);
    assert_eq!(find(&cs, "secrets").detail, "KWallet");
}

#[test]
fn a_locked_gnome_keyring_gets_the_pam_line() {
    let cs = secrets_by("gnome-keyring-d", Keyring::Locked);
    let k = find(&cs, "keyring");
    assert_eq!(k.status, CheckStatus::Warn);
    assert!(k.fix.as_deref().unwrap().contains("enableGnomeKeyring"));
}

#[test]
fn another_provider_never_gets_a_gnome_line() {
    for state in [Keyring::Locked, Keyring::NoDefault, Keyring::Unknown] {
        for comm in ["keepassxc", "kwalletd6", "some-vault"] {
            let cs = secrets_by(comm, state);
            no_gnome_line(&cs);
            assert!(
                cs.iter()
                    .filter(|c| c.id == "secrets" || c.id == "keyring")
                    .all(|c| c.fix.is_none()),
                "{comm} {state:?}: {cs:?}"
            );
        }
    }
    let k = secrets_by("keepassxc", Keyring::Locked);
    assert_eq!(find(&k, "keyring").detail, "locked");
}

#[test]
fn an_unread_keyring_claims_nothing() {
    let cs = secrets_by("gnome-keyring-d", Keyring::Unknown);
    assert!(cs.iter().all(|c| c.id != "keyring"), "{cs:?}");
    assert_eq!(find(&cs, "secrets").status, CheckStatus::Ok);
    let cs = secrets_by("keepassxc", Keyring::NoDefault);
    let k = find(&cs, "keyring");
    assert_eq!(k.status, CheckStatus::Warn);
    assert_eq!(k.detail, "no default collection");
}

#[spectra_core::rt::test]
async fn secrets_on_demand_is_not_a_warning() {
    let bus = FakeBus {
        activatable: ["org.freedesktop.secrets".to_string()].into(),
        ..Default::default()
    };
    let cs = run(&deps_with(bus, FakeProcs::default()), &cx(), &[], LIMIT).await;
    let s = find(&cs, "secrets");
    assert_eq!(
        (s.status, s.detail.as_str()),
        (CheckStatus::Ok, "starts on demand")
    );
    assert!(s.fix.is_none() && cs.iter().all(|c| c.id != "keyring"));
}

#[spectra_core::rt::test]
async fn polkit_and_notifications_only_when_on() {
    let (_, d) = healthy();
    let cs = run(&d, &Context::default(), &[], LIMIT).await;
    assert!(
        cs.iter()
            .all(|c| c.id != "polkit" && c.id != "notifications")
    );
}

fn extra(name: &str, argv: &[&str]) -> Extra {
    Extra {
        name: name.into(),
        check: argv.iter().map(|s| s.to_string()).collect(),
        fix: Some("sudo tailscale up".into()),
        help: Some("https://tailscale.com/kb".into()),
    }
}

#[spectra_core::rt::test]
async fn extra_checks_run_their_argv() {
    let (_, d) = healthy();
    let ex = [
        extra("ok", &["true"]),
        extra("fails", &["false"]),
        extra("missing", &["spectra-no-such-command-xyz"]),
        extra("slow", &["sleep", "10"]),
        // An argv, not a shell line: the `;` is an argument.
        extra("no shell", &["test", "1", "=", "1;", "false"]),
    ];
    let t0 = std::time::Instant::now();
    let cs = run(&d, &Context::default(), &ex, Duration::from_millis(300)).await;
    assert!(t0.elapsed() < Duration::from_secs(5));
    let e = |i: usize| find(&cs, &format!("extra:{i}"));
    assert_eq!(e(0).status, CheckStatus::Ok);
    assert_eq!(e(0).fix.as_deref(), Some("sudo tailscale up"));
    assert_eq!(e(1).status, CheckStatus::Fail);
    assert_eq!(e(1).detail, "false: exit 1");
    assert_eq!(e(2).status, CheckStatus::Fail);
    assert!(e(3).detail.contains("no answer"), "{:?}", e(3));
    assert_eq!(e(4).status, CheckStatus::Fail);
    assert_eq!(e(4).help.as_deref(), Some("https://tailscale.com/kb"));
}

#[spectra_core::rt::test]
async fn no_notification_owner_gets_no_stop_line() {
    let cs = run(
        &deps_with(FakeBus::default(), FakeProcs::default()),
        &cx(),
        &[],
        LIMIT,
    )
    .await;
    let n = find(&cs, "notifications");
    assert_eq!(n.status, CheckStatus::Fail);
    assert!(n.fix.is_none(), "{n:?}");
}

#[test]
fn nix_wrapped_names_are_known() {
    use crate::checks::bus::provider;
    assert_eq!(provider(".gnome-keyring-"), "GNOME Keyring");
    assert_eq!(provider(".keepassxc-wrap"), "KeePassXC");
    assert_eq!(provider(".kwalletd6-wrap"), "KWallet");
    assert_eq!(provider("pass-secret-ser"), "pass-secret-ser");
}

mod check_rows;
mod config;
mod fakes;

use std::path::Path;
use std::sync::Arc;
use std::time::Duration;

use spectra_core::bus::{Bus, Event};
use spectra_core::model::{BoundGlobals, CheckStatus, Mode, WelcomeInfo, WelcomeOp};
use spectra_core::protocol::ClientMsg;
use spectra_core::rt::sync::broadcast::Receiver;
use spectra_core::rt::time::{advance, timeout};

use super::*;
use fakes::{FakeUnits, healthy};

struct T {
    bus: Bus,
    rx: Receiver<Event>,
    units: Arc<FakeUnits>,
    _dir: tempfile::TempDir,
    path: PathBuf,
}

fn start_with(cfg: Config, first: bool, done: bool) -> T {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("state/spectra/welcome.json");
    if done {
        store::write_done(&path, vec!["vault".into()]).unwrap();
    }
    let (units, deps) = healthy();
    let bus = Bus::new();
    let rx = bus.subscribe();
    let s = Setup {
        cfg,
        cx: checks::Context {
            notifications: true,
            polkit: None,
        },
        deps,
        path: path.clone(),
        first,
        extra_limit: Duration::from_secs(1),
    };
    spectra_core::rt::spawn(run(bus.clone(), s));
    T {
        bus,
        rx,
        units,
        _dir: dir,
        path,
    }
}

fn start(first: bool, done: bool) -> T {
    start_with(Config::default(), first, done)
}

impl T {
    /// The next welcome part published.
    async fn info(&mut self) -> WelcomeInfo {
        loop {
            let e = timeout(Duration::from_secs(5), self.rx.recv())
                .await
                .expect("no welcome state")
                .unwrap();
            if let Some(i) = e.part::<WelcomeInfo>() {
                return i.clone();
            }
        }
    }

    fn op(&self, op: WelcomeOp, skipped: &[&str]) {
        self.bus.publish(Event::Client(ClientMsg::Welcome {
            op,
            skipped: skipped.iter().map(|s| s.to_string()).collect(),
        }));
    }

    fn started(&self) -> Vec<String> {
        self.units.started.lock().unwrap().clone()
    }
}

fn exists(p: &Path) -> bool {
    p.exists()
}

#[spectra_core::rt::test]
async fn first_login_is_due_and_done_starts_the_target() {
    let mut t = start(true, false);
    let i = t.info().await;
    assert!(i.enable && !i.done && i.due);
    assert!(t.started().is_empty());
    t.op(WelcomeOp::Done, &["music"]);
    let i = t.info().await;
    assert!(i.done && !i.due && i.signed_in);
    assert_eq!(i.skipped, ["music"]);
    assert_eq!(t.started(), [units::SIGNED_IN]);
    let st = store::read(&t.path).unwrap();
    assert!(st.done);
    assert_eq!(st.version, 1);
}

#[spectra_core::rt::test]
async fn a_later_login_starts_the_target_at_once() {
    let mut t = start(true, true);
    let i = t.info().await;
    assert!(i.done && !i.due);
    assert_eq!(i.skipped, ["vault"]);
    let i = t.info().await;
    assert!(i.signed_in);
    assert_eq!(t.started(), [units::SIGNED_IN]);
}

#[spectra_core::rt::test]
async fn a_config_reload_starts_nothing() {
    let mut t = start(false, true);
    t.info().await;
    spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
    assert!(t.started().is_empty());
}

#[spectra_core::rt::test(paused)]
async fn the_timeout_starts_the_target_with_a_notice() {
    let mut t = start(true, false);
    t.info().await;
    advance(Duration::from_secs(9 * 60)).await;
    assert!(t.started().is_empty());
    advance(Duration::from_secs(61)).await;
    let notice = loop {
        match t.rx.recv().await.unwrap() {
            Event::Notice { summary, .. } => break summary,
            _ => continue,
        }
    };
    assert!(notice.contains("started"), "{notice}");
    assert_eq!(t.started(), [units::SIGNED_IN]);
}

#[spectra_core::rt::test(paused)]
async fn no_notice_when_the_vault_started_it_already() {
    let mut t = start(true, false);
    t.info().await;
    t.units
        .active
        .lock()
        .unwrap()
        .insert(units::SIGNED_IN.into());
    advance(Duration::from_secs(11 * 60)).await;
    t.op(WelcomeOp::Done, &[]);
    t.info().await;
    assert!(t.started().is_empty());
}

#[spectra_core::rt::test]
async fn never_due_in_game_share_or_lock_and_not_after_close() {
    let mut t = start(true, false);
    assert!(t.info().await.due);
    for m in [Mode::Gaming, Mode::Sharing, Mode::Locked] {
        t.bus.publish(Event::ModesChanged(vec![m]));
        assert!(!t.info().await.due);
        t.bus.publish(Event::ModesChanged(vec![]));
        assert!(t.info().await.due);
    }
    t.op(WelcomeOp::Close, &[]);
    assert!(!t.info().await.due);
    // Esc is not done: the next login shows it again.
    assert!(!exists(&t.path));
}

#[spectra_core::rt::test]
async fn off_is_never_due_but_opens() {
    let cfg = Config {
        enable: false,
        ..Default::default()
    };
    let mut t = start_with(cfg, true, false);
    assert!(!t.info().await.due);
    t.op(WelcomeOp::Open, &[]);
    assert_eq!(t.info().await.open, 1);
}

#[spectra_core::rt::test]
async fn shown_asks_for_binds_and_runs_the_checks() {
    let mut t = start(true, false);
    t.info().await;
    t.op(WelcomeOp::Shown, &[]);
    let mut asked = false;
    let i = loop {
        let e = t.rx.recv().await.unwrap();
        asked |= e == Event::BindsQuery;
        if let Some(i) = e.part::<WelcomeInfo>()
            && !i.checking
        {
            break i.clone();
        }
    };
    assert!(asked);
    let ids: Vec<_> = i.checks.iter().map(|c| c.id.as_str()).collect();
    assert_eq!(
        ids,
        [
            "notifications",
            "secrets",
            "keyring",
            "portal",
            "portal-hyprland",
            "session"
        ]
    );
    assert!(
        i.checks.iter().all(|c| c.status == CheckStatus::Ok),
        "{i:?}"
    );
    t.bus.publish(Event::BoundGlobals(Some(BoundGlobals {
        names: vec!["lock".into()],
        opaque: 0,
    })));
    let k = t.info().await.keys;
    assert!(k.read && k.bound == 1);
    assert!(k.unbound.iter().all(|u| u.name != "lock"));
}

#[spectra_core::rt::test]
async fn the_polkit_check_follows_the_polkit_part() {
    let mut t = start(true, false);
    t.info().await;
    let polkit = spectra_core::slice::Slice::new(Polkit { enable: true });
    t.bus.publish(Event::Slice(polkit));
    t.op(WelcomeOp::Check, &[]);
    let i = t.info().await;
    assert!(i.checking);
    assert!(i.checks.iter().any(|c| c.id == "polkit"));
}

/// A stand-in for the polkit feature's part (on its own branch).
#[derive(serde::Serialize)]
struct Polkit {
    enable: bool,
}
spectra_core::part!(Polkit = "polkit");

#[spectra_core::rt::test]
async fn reset_forgets_the_file_without_showing_again_now() {
    let mut t = start(true, true);
    assert!(t.info().await.done);
    t.op(WelcomeOp::Reset, &[]);
    let i = loop {
        let i = t.info().await;
        if !i.done {
            break i;
        }
    };
    assert!(!i.due);
    assert!(!exists(&t.path));
}

use super::*;
use spectra_core::bus::{Bus, Event};
use spectra_core::feature::Feature;
use spectra_core::launch::Launch;
use spectra_core::model::{LauncherInfo, LauncherLook, LauncherPosition};
use spectra_core::protocol::ClientMsg;
use std::sync::{Arc, Mutex};

async fn next_info(
    rx: &mut spectra_core::rt::sync::broadcast::Receiver<Event>,
) -> Arc<LauncherInfo> {
    loop {
        if let Event::LauncherChanged(i) = rx.recv().await.unwrap() {
            return i;
        }
    }
}

fn cfg() -> Config {
    Config {
        hidden: vec!["h.desktop".into()],
        terminal: vec!["foot".into(), "-e".into()],
        look: LauncherLook::Filled,
        position: LauncherPosition::Top,
        favourites: vec!["firefox".into()],
        ..Config::default()
    }
}

#[derive(Default)]
struct FakeRunner(Mutex<Vec<Launch>>);

impl FakeRunner {
    fn argvs(&self) -> Vec<Vec<String>> {
        self.0
            .lock()
            .unwrap()
            .iter()
            .map(|l| l.argv.clone())
            .collect()
    }
}

impl Runner for FakeRunner {
    fn run(&self, app: &Launch) -> std::io::Result<()> {
        self.0.lock().unwrap().push(app.clone());
        Ok(())
    }
}

fn deps(runner: Arc<FakeRunner>) -> Deps {
    Deps {
        features: Features::default(),
        probe: None,
        runner,
    }
}

#[spectra_core::rt::test]
async fn publishes_commands_and_runs_only_run_rows() {
    let dir = tempfile::tempdir().unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let runner = Arc::new(FakeRunner::default());
    let task = spectra_core::rt::spawn(run(
        bus.clone(),
        cfg(),
        dir.path().join("launcher.json"),
        deps(runner.clone()),
    ));
    let info = next_info(&mut rx).await;
    assert_eq!(info.prefix, ">");
    assert_eq!(info.countdown_s, 5);
    assert!(info.commands.iter().any(|c| c.id == "power.shutdown"));
    for id in [
        "power.lock",
        "dnd",
        "power.hibernate",
        "power.shutdown",
        "x",
    ] {
        bus.publish(Event::Client(ClientMsg::LauncherRun { id: id.into() }));
    }
    // The loop has seen them all once it answers the launch after them.
    bus.publish(Event::Client(ClientMsg::Launched {
        app: "firefox".into(),
    }));
    next_info(&mut rx).await;
    assert_eq!(
        runner.argvs(),
        vec![vec!["systemctl".to_string(), "poweroff".to_string()]]
    );
    task.abort();
}

#[spectra_core::rt::test]
async fn publishes_on_start_and_launch() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("launcher.json");
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let task = spectra_core::rt::spawn(run(
        bus.clone(),
        cfg(),
        path.clone(),
        deps(Default::default()),
    ));
    let first = next_info(&mut rx).await;
    assert!(first.counts.is_empty());
    assert_eq!(first.hidden, vec!["h.desktop".to_string()]);
    assert_eq!(first.terminal, vec!["foot".to_string(), "-e".to_string()]);
    assert_eq!(first.look, LauncherLook::Filled);
    assert_eq!(first.position, LauncherPosition::Top);
    assert_eq!(first.favourites, vec!["firefox".to_string()]);
    bus.publish(Event::Client(ClientMsg::Launched {
        app: "firefox".into(),
    }));
    let second = next_info(&mut rx).await;
    assert_eq!(second.counts.get("firefox"), Some(&1));
    assert!(
        std::fs::read_to_string(&path)
            .unwrap()
            .contains("\"firefox\":1")
    );
    task.abort();
}

#[spectra_core::rt::test]
async fn corrupt_file_kept_and_empty_start() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("launcher.json");
    std::fs::write(&path, "garbage").unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let task = spectra_core::rt::spawn(run(
        bus.clone(),
        cfg(),
        path.clone(),
        deps(Default::default()),
    ));
    assert!(next_info(&mut rx).await.counts.is_empty());
    assert!(dir.path().join("launcher.json.corrupt").exists());
    task.abort();
}

#[spectra_core::rt::test]
async fn non_utf8_file_kept_and_empty_start() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("launcher.json");
    std::fs::write(&path, [0xff, 0xfe, 0x00, 0xc3]).unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let task = spectra_core::rt::spawn(run(
        bus.clone(),
        cfg(),
        path.clone(),
        deps(Default::default()),
    ));
    assert!(next_info(&mut rx).await.counts.is_empty());
    assert!(dir.path().join("launcher.json.corrupt").exists());
    task.abort();
}

#[test]
fn config_look_position_favourites() {
    let c = Config::default();
    assert_eq!(c.look, LauncherLook::Tint);
    assert_eq!(c.position, LauncherPosition::Bottom);
    assert!(c.favourites.is_empty());
    let c: Config = toml::from_str(
        r#"look = "filled"
position = "corner"
favourites = ["firefox", "kitty"]"#,
    )
    .unwrap();
    assert_eq!(c.look, LauncherLook::Filled);
    assert_eq!(c.position, LauncherPosition::Corner);
    assert_eq!(
        c.favourites,
        vec!["firefox".to_string(), "kitty".to_string()]
    );
    for (s, want) in [
        ("top", LauncherPosition::Top),
        ("center", LauncherPosition::Center),
        ("bar", LauncherPosition::Bar),
        ("bottom", LauncherPosition::Bottom),
    ] {
        let c: Config = toml::from_str(&format!("position = \"{s}\"")).unwrap();
        assert_eq!(c.position, want);
    }
    assert!(toml::from_str::<Config>(r#"look = "glass""#).is_err());
    assert!(toml::from_str::<Config>(r#"position = "left""#).is_err());
    assert!(toml::from_str::<Config>(r#"favourites = "firefox""#).is_err());
}

#[test]
fn config_rejects_unknown_and_empty_terminal() {
    assert!(toml::from_str::<Config>("hiden = []").is_err());
    let bad = Config {
        terminal: vec![],
        ..Config::default()
    };
    let err = bad.validate().unwrap_err().to_string();
    assert_eq!(err, "launcher.terminal must not be empty");
    assert!(Config::default().validate().is_ok());
}

#[test]
fn config_super_tap() {
    use spectra_core::model::{SuperTap, SuperTapWhen};
    assert_eq!(
        Config::default().super_tap,
        SuperTap {
            when: SuperTapWhen::NotFullscreen,
            hold_ms: 400
        }
    );
    let c: Config = toml::from_str("[super_tap]\nwhen = \"always\"\nhold_ms = 250").unwrap();
    assert_eq!(c.super_tap.when, SuperTapWhen::Always);
    assert_eq!(c.super_tap.hold_ms, 250);
    let c: Config = toml::from_str("super_tap.when = \"off\"").unwrap();
    assert_eq!(c.super_tap.when, SuperTapWhen::Off);
    assert_eq!(c.super_tap.hold_ms, 400);
    assert!(toml::from_str::<Config>("super_tap.when = \"never\"").is_err());
    assert!(toml::from_str::<Config>("super_tap.hold = 3").is_err());
    let slow: Config = toml::from_str("super_tap.hold_ms = 5000").unwrap();
    assert_eq!(
        slow.validate().unwrap_err().to_string(),
        "launcher.super_tap.hold_ms must be 50-2000"
    );
}

#[spectra_core::rt::test]
async fn power_rows_follow_the_probe() {
    let dir = tempfile::tempdir().unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let runner = Arc::new(FakeRunner::default());
    let mut d = deps(runner.clone());
    d.probe = Some(Box::pin(async {
        commands::power::PowerAvail {
            hibernate: true,
            firmware: false,
        }
    }));
    let task = spectra_core::rt::spawn(run(bus.clone(), cfg(), dir.path().join("l.json"), d));
    // At once without hibernate, then again with it.
    let first = next_info(&mut rx).await;
    assert!(!first.commands.iter().any(|c| c.id == "power.hibernate"));
    let second = next_info(&mut rx).await;
    assert!(second.commands.iter().any(|c| c.id == "power.hibernate"));
    bus.publish(Event::Client(ClientMsg::LauncherRun {
        id: "power.hibernate".into(),
    }));
    bus.publish(Event::Client(ClientMsg::Launched {
        app: "firefox".into(),
    }));
    next_info(&mut rx).await;
    assert_eq!(
        runner.argvs(),
        vec![vec!["systemctl".to_string(), "hibernate".to_string()]]
    );
    task.abort();
}

#[spectra_core::rt::test]
async fn a_rule_runs_a_power_command_or_says_why_not() {
    let dir = tempfile::tempdir().unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let runner = Arc::new(FakeRunner::default());
    let task = spectra_core::rt::spawn(run(
        bus.clone(),
        cfg(),
        dir.path().join("launcher.json"),
        deps(runner.clone()),
    ));
    next_info(&mut rx).await;
    let act = |p: serde_json::Value| Event::Action {
        kind: "launcher.power".into(),
        params: p,
        cause: vec!["low".into()],
    };
    for p in ["suspend", "hibernate", "logout", "lock"] {
        bus.publish(act(serde_json::json!(p)));
    }
    let mut failed = Vec::new();
    let mut locked = false;
    while let Ok(Ok(e)) =
        spectra_core::rt::time::timeout(std::time::Duration::from_millis(200), rx.recv()).await
    {
        match e {
            Event::ActionFailed { rule, error } => failed.push(format!("{rule}: {error}")),
            Event::LockRequest => locked = true,
            _ => {}
        }
    }
    assert_eq!(
        runner.argvs(),
        vec![vec!["systemctl".to_string(), "suspend".to_string()]]
    );
    // No logind answer: no hibernate; log out is the shell's.
    assert_eq!(failed.len(), 2, "{failed:?}");
    assert!(failed[0].contains("hibernate") && failed[1].contains("logout"));
    assert!(locked);
    assert!(
        LauncherFeature {
            cfg: cfg(),
            deps: deps(runner)
        }
        .reactions()
        .actions
        .iter()
        .any(|a| a.kind == "launcher.power")
    );
    task.abort();
}

#[spectra_core::rt::test]
async fn run_rows_are_named_after_their_program() {
    let dir = tempfile::tempdir().unwrap();
    let bus = Bus::new();
    let mut rx = bus.subscribe();
    let runner = Arc::new(FakeRunner::default());
    let mut c = cfg();
    c.commands = vec![config::CustomCommand {
        command: vec!["/usr/bin/kitty".into(), "-e".into(), "btop".into()],
        name: "Top".into(),
        description: String::new(),
        icon: "terminal".into(),
        dangerous: false,
    }];
    let task = spectra_core::rt::spawn(run(
        bus.clone(),
        c,
        dir.path().join("l.json"),
        deps(runner.clone()),
    ));
    next_info(&mut rx).await;
    bus.publish(Event::Client(ClientMsg::LauncherRun {
        id: "custom.0".into(),
    }));
    bus.publish(Event::Client(ClientMsg::Launched {
        app: "firefox".into(),
    }));
    next_info(&mut rx).await;
    let got = runner.0.lock().unwrap().clone();
    assert_eq!(got.len(), 1);
    assert_eq!(got[0].name, "kitty");
    assert_eq!(got[0].argv[0], "/usr/bin/kitty");
    task.abort();
}

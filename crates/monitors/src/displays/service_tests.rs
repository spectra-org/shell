use super::*;
use crate::displays::RescueMode;
use crate::displays::fake::{FakeBackend, FakeStore, output};
use spectra_core::rt::time::{Duration, sleep};

fn laptop() -> Vec<Output> {
    vec![output("eDP-1", "P", 1920, 1200, 0, 0)]
}

fn docked(port: &str) -> Vec<Output> {
    vec![
        output("eDP-1", "P", 1920, 1200, 0, 0),
        output(port, "X", 2560, 1440, 1920, 0),
    ]
}

async fn service(outputs: Vec<Output>) -> (Displays, FakeBackend, FakeStore) {
    let b = FakeBackend::with(outputs);
    let st = FakeStore::default();
    let mut d = Displays::new(Config::default(), Arc::new(b.clone()), Box::new(st.clone()));
    d.refresh().await;
    (d, b, st)
}

fn now(b: &FakeBackend) -> Vec<OutputSetting> {
    b.seen().outputs.iter().map(|o| o.now.clone()).collect()
}

#[spectra_core::rt::test]
async fn a_try_is_kept_as_the_sets_profile() {
    let (mut d, b, st) = service(docked("DP-1")).await;
    assert!(
        !d.new_set,
        "the first set at start, nothing saved yet: no notice"
    );
    let mut s = now(&b);
    s[1].x = -2560;
    s[1].scale = 1.5; // snapped to 1.5 (divides 2560x1440 evenly)
    d.client(&ClientMsg::DisplaysApply { outputs: s }).await;
    assert!(d.trying.is_some());
    assert_eq!(b.seen().outputs[1].now.x, -2560);
    assert_eq!(d.info().unwrap().trying.unwrap().seconds, 15);
    d.client(&ClientMsg::DisplaysKeep).await;
    assert!(d.trying.is_none());
    assert_eq!(b.seen().kept.len(), 1);
    let saved = st.0.lock().unwrap().clone();
    let p = &saved.profiles["serial:P + serial:X"];
    assert_eq!(p.outputs[1].x, -2560);
    assert_eq!(p.outputs[1].key, "serial:X");
}

#[spectra_core::rt::test(paused)]
async fn no_answer_goes_back() {
    let (mut d, b, st) = service(docked("DP-1")).await;
    let before = now(&b);
    d.client(&ClientMsg::DisplaysPreset {
        preset: "only".into(),
        output: Some("DP-1".into()),
    })
    .await;
    assert!(!b.seen().outputs[0].now.enabled);
    sleep(Duration::from_secs(10)).await;
    d.expire().await;
    assert!(d.trying.is_some(), "not yet");
    sleep(Duration::from_secs(6)).await;
    d.expire().await;
    assert!(d.trying.is_none());
    assert_eq!(now(&b), before);
    assert!(st.0.lock().unwrap().profiles.is_empty());
    assert!(b.seen().kept.is_empty());
}

#[spectra_core::rt::test]
async fn a_second_try_goes_back_to_the_first_ones_before() {
    let (mut d, b, _) = service(docked("DP-1")).await;
    let before = now(&b);
    for p in ["mirror", "extend"] {
        d.client(&ClientMsg::DisplaysPreset {
            preset: p.into(),
            output: None,
        })
        .await;
    }
    d.client(&ClientMsg::DisplaysRevert).await;
    assert_eq!(now(&b), before);
}

#[spectra_core::rt::test]
async fn a_known_set_gets_its_layout_back_on_any_port() {
    let (mut d, b, _) = service(docked("DP-1")).await;
    let mut s = now(&b);
    s[1].x = -2560;
    d.try_layout(s).await;
    d.keep().await;

    // Undocked: the laptop alone, nothing to arrange, no notice.
    b.seen().outputs = laptop();
    d.refresh().await;
    assert!(!d.new_set);
    // An unknown pair: the notice.
    b.seen().outputs = vec![
        laptop()[0].clone(),
        output("DP-9", "Y", 2560, 1440, 1920, 0),
    ];
    d.refresh().await;
    assert!(d.new_set);
    // Docked again on another port, Hyprland placing it its own way.
    b.seen().outputs = docked("DP-5");
    d.refresh().await;
    assert!(!d.new_set);
    assert_eq!(b.seen().outputs[1].now.x, -2560);
    assert_eq!(b.seen().kept.len(), 2, "the file follows the set");
    // Again: already running it, nothing applied.
    let n = b.seen().applied.len();
    d.seen_monitors = None;
    d.set = None;
    d.refresh().await;
    assert_eq!(b.seen().applied.len(), n);
}

#[spectra_core::rt::test]
async fn the_lid_wins_over_a_saved_layout() {
    let (mut d, b, _) = service(docked("DP-1")).await;
    d.keep().await;
    b.seen().outputs = laptop();
    d.refresh().await;
    d.lid(true);
    let mut back = docked("DP-1");
    back[1].now.x = 5000;
    b.seen().outputs = back;
    d.refresh().await;
    let s = now(&b);
    assert!(!s[0].enabled, "the panel stays off");
    assert_eq!(s[1].x, 1920);
    // The saved layout still has it on.
    assert!(b.seen().kept.last().unwrap()[0].enabled);
}

#[spectra_core::rt::test]
async fn a_bad_layout_is_refused() {
    let (mut d, b, _) = service(docked("DP-1")).await;
    let mut s = now(&b);
    s[1].x = 100;
    d.try_layout(s).await;
    assert!(d.trying.is_none());
    assert!(b.seen().applied.is_empty());
    assert_eq!(d.error.as_deref(), Some("eDP-1 and DP-1 overlap"));
}

#[spectra_core::rt::test]
async fn the_main_monitor_is_per_set_and_back_to_config() {
    let (mut d, b, st) = service(docked("DP-1")).await;
    d.client(&ClientMsg::DisplaysMain {
        output: Some("DP-1".into()),
    })
    .await;
    assert_eq!(d.main_override().as_deref(), Some("serial:X"));
    assert!(st.0.lock().unwrap().profiles.len() == 1);
    b.seen().outputs = laptop();
    d.refresh().await;
    assert_eq!(d.main_override(), None);
    b.seen().outputs = docked("DP-1");
    d.refresh().await;
    d.client(&ClientMsg::DisplaysMain { output: None }).await;
    assert_eq!(d.main_override(), None);
}

#[spectra_core::rt::test]
async fn snapping_answers_with_the_seq() {
    let (mut d, b, _) = service(docked("DP-1")).await;
    let mut s = now(&b);
    s[1].x = 1950;
    s[1].y = 20;
    d.client(&ClientMsg::DisplaysSnap {
        seq: 7,
        outputs: s,
        moved: "DP-1".into(),
    })
    .await;
    let got = d.info().unwrap().snapped.unwrap();
    assert_eq!(got.seq, 7);
    assert_eq!((got.outputs[1].x, got.outputs[1].y), (1920, 0));
    assert!(d.info().is_none(), "unchanged");
}

fn snap(mons: &[(&str, &str)], wins: &[(&str, i64, &str)]) -> Snapshot {
    use spectra_core::model::{Monitor, Window};
    Snapshot {
        monitors: mons
            .iter()
            .map(|(n, s)| Monitor {
                name: (*n).into(),
                serial: (*s).into(),
                ..Monitor::default()
            })
            .collect(),
        windows: wins
            .iter()
            .map(|(a, ws, m)| Window {
                address: (*a).into(),
                workspace: *ws,
                monitor: (*m).into(),
                ..Window::default()
            })
            .collect(),
    }
}

#[spectra_core::rt::test]
async fn per_monitor_workspaces_rescue_windows_into_slots() {
    let b = FakeBackend::with(docked("DP-1"));
    b.seen().scheme =
        WorkspaceScheme::PerOutput([("eDP-1".into(), (1, 10)), ("DP-1".into(), (11, 20))].into());
    let st = FakeStore::default();
    let mut d = Displays::new(Config::default(), Arc::new(b.clone()), Box::new(st.clone()));
    let main = Some("eDP-1".to_string());
    let desk = [("eDP-1", "P"), ("DP-1", "X")];
    d.snapshot(
        &snap(&desk, &[("0xa", 12, "DP-1")]),
        main.clone(),
        MainFrom::Config,
        false,
    )
    .await;
    b.seen().outputs = laptop();
    b.seen().scheme = WorkspaceScheme::PerOutput([("eDP-1".into(), (1, 10))].into());
    let alone = [("eDP-1", "P")];
    d.snapshot(
        &snap(&alone, &[("0xa", 12, "eDP-1")]),
        main,
        MainFrom::Config,
        false,
    )
    .await;
    let moved = b.seen().windows.clone();
    assert_eq!(moved.len(), 1);
    assert_eq!(
        (moved[0].workspace, moved[0].monitor.as_str()),
        (2, "eDP-1")
    );
    assert!(b.seen().moves.is_empty(), "no workspace moves");
    assert_eq!(st.load().away["0xa"].home, "serial:X");
}

#[test]
fn rescue_takes_a_mode_or_a_bool() {
    let parse = |s: &str| toml::from_str::<Config>(s).map(|c| c.rescue);
    assert_eq!(parse("").unwrap(), RescueMode::Auto);
    assert_eq!(parse("rescue = true").unwrap(), RescueMode::Auto);
    assert_eq!(parse("rescue = false").unwrap(), RescueMode::Off);
    assert_eq!(parse("rescue = \"windows\"").unwrap(), RescueMode::Windows);
    assert_eq!(
        parse("rescue = \"workspaces\"").unwrap(),
        RescueMode::Workspaces
    );
    assert!(parse("rescue = \"both\"").is_err());
}

use super::*;
use crate::displays::fake::output;

#[test]
fn a_profile_follows_its_monitors_across_ports() {
    let a = vec![
        output("eDP-1", "P", 1920, 1200, 0, 0),
        output("DP-1", "X", 2560, 1440, 1920, 0),
    ];
    let mut s: Vec<OutputSetting> = a.iter().map(|o| o.now.clone()).collect();
    s[1].mirror = Some("eDP-1".into());
    let p = profile(&a, &s, Some("serial:X".into()));
    assert_eq!(p.outputs[1].mirror.as_deref(), Some("serial:P"));
    assert_eq!(set_key(&a), "serial:P + serial:X");

    // The same monitors, the external on another port.
    let b = vec![
        output("eDP-1", "P", 1920, 1200, 0, 0),
        output("DP-7", "X", 2560, 1440, 0, 0),
    ];
    assert_eq!(set_key(&b), set_key(&a));
    let back = settings(&p, &b).unwrap();
    assert_eq!(back[1].output, "DP-7");
    assert_eq!(back[1].x, 1920);
    assert_eq!(back[1].mirror.as_deref(), Some("eDP-1"));
    assert!(differs(&b, &back));

    // A monitor of the profile missing: no settings.
    assert_eq!(settings(&p, &b[..1]), None);
}

#[test]
fn differs_ignores_rounding_and_off_outputs_details() {
    let a = vec![output("DP-1", "X", 2560, 1440, 0, 0)];
    let mut w = vec![a[0].now.clone()];
    w[0].scale = 1.004;
    w[0].mode.refresh += 0.2;
    assert!(!differs(&a, &w));
    w[0].enabled = false;
    assert!(differs(&a, &w));
    let mut off = a.clone();
    off[0].now.enabled = false;
    off[0].now.x = 99;
    assert!(!differs(&off, &w));
}

#[test]
fn names_and_forgetting() {
    let a = vec![
        output("eDP-1", "P", 1920, 1200, 0, 0),
        output("DP-1", "X", 2560, 1440, 1920, 0),
    ];
    let mut st = Store::default();
    st.profiles.insert(set_key(&a), profile(&a, &[], None));
    assert_eq!(st.profiles[&set_key(&a)].name, "Model DP-1");
    assert_eq!(
        summaries(&st, Some(&set_key(&a)))[0],
        ProfileSummary {
            name: "Model DP-1".into(),
            key: set_key(&a),
            current: true
        }
    );
    assert!(!forget(&mut st, "nothing"));
    assert!(forget(&mut st, "model dp-1"));
    assert!(st.profiles.is_empty());
}

#[test]
fn the_file_store_round_trips() {
    let dir = tempfile::tempdir().unwrap();
    let fs = FileStore(dir.path().join("displays.json"));
    let mut st = fs.load();
    assert_eq!(st, Store::default());
    st.homes.insert(3, "serial:X".into());
    fs.save(&st);
    assert_eq!(fs.load(), st);
}

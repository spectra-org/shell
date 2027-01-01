//! Deliveries: snapshots, patches, events, many, config@1 and views@1.

use super::*;

#[spectra_core::rt::test]
async fn snapshot_then_patches_and_absent_when_the_provider_goes() {
    let r = start(&[WIFI, BAR], BTreeMap::new(), json!({}));
    let bar = joined(&r, "bar").await;
    subscribe(&bar, Some("bar"), "network@1");
    assert!(matches!(recv(&bar).await, Out::Absent { reason, .. } if reason.contains("wifi")));
    let wifi = joined(&r, "wifi").await;
    publish(&wifi, "wifi", json!({"enabled": true, "current": null}));
    let snap = json!({"enabled": true, "current": null});
    assert_eq!(
        recv(&bar).await,
        Out::Snapshot {
            node: Some("bar".into()),
            contract: net(),
            state: snap
        }
    );
    publish(&wifi, "wifi", json!({"enabled": true, "current": "home"}));
    assert_eq!(
        recv(&bar).await,
        Out::Patch {
            node: Some("bar".into()),
            contract: net(),
            patch: json!({"current": "home"})
        }
    );
    // An observer gets the snapshot at once.
    let obs = r.connect();
    subscribe(&obs, None, "network@1");
    assert!(matches!(recv(&obs).await, Out::Snapshot { state, .. } if state["current"] == "home"));
    drop(wifi);
    assert!(matches!(recv(&bar).await, Out::Absent { .. }));
}

#[spectra_core::rt::test]
async fn events_reach_subscribers_and_bad_state_is_refused() {
    let r = start(&[WIFI, BAR], BTreeMap::new(), json!({}));
    let wifi = joined(&r, "wifi").await;
    let bar = joined(&r, "bar").await;
    subscribe(&bar, Some("bar"), "network@1");
    assert!(matches!(recv(&bar).await, Out::Absent { .. }));
    publish(&wifi, "wifi", json!({"enabled": 3}));
    assert!(matches!(recv(&wifi).await, Out::Error { message } if message.contains("rejected")));
    wifi.send(In::Event {
        node: "wifi".into(),
        contract: net(),
        name: "connection_failed".into(),
        data: json!({"name": "home"}),
    });
    assert!(
        matches!(recv(&bar).await, Out::Event { name, from, .. } if name == "connection_failed" && from == "wifi")
    );
}

#[spectra_core::rt::test]
async fn many_collects_by_node_and_config_is_scoped() {
    let a = "name = \"a\"\nprovides = [\"indicator@1\"]\nprocess = \"qs\"";
    let b = "name = \"b\"\nprovides = [\"indicator@1\"]\nprocess = \"qs\"";
    let bar =
        "name = \"bar\"\nneeds = [\"indicator@1\", \"config@1\"]\nprocess = \"qs\"\nalways = true";
    let r = start(
        &[a, b, bar, WIFI],
        BTreeMap::new(),
        json!({"bar": {"size": 3}, "wifi": {"x": 1}}),
    );
    let bar = joined(&r, "bar").await;
    subscribe(&bar, Some("bar"), "config@1");
    assert!(matches!(recv(&bar).await, Out::Snapshot { state, .. } if state == json!({"size": 3})));
    let ind = ContractId::parse("indicator@1").unwrap();
    let (ca, cb) = (joined(&r, "a").await, joined(&r, "b").await);
    subscribe(&bar, None, "indicator@1");
    assert!(matches!(recv(&bar).await, Out::Absent { .. }));
    ca.send(In::Publish {
        node: "a".into(),
        contract: ind.clone(),
        patch: json!({"icon": "x"}),
    });
    assert!(
        matches!(recv(&bar).await, Out::Snapshot { state, .. } if state == json!({"a": {"icon": "x"}}))
    );
    cb.send(In::Publish {
        node: "b".into(),
        contract: ind.clone(),
        patch: json!({"icon": "y"}),
    });
    assert!(
        matches!(recv(&bar).await, Out::Patch { patch, .. } if patch == json!({"b": {"icon": "y"}}))
    );
    drop(ca);
    assert!(matches!(recv(&bar).await, Out::Patch { patch, .. } if patch == json!({"a": null})));
    r.reload(json!({"bar": {"size": 4}}));
    let m = recv(&bar).await;
    assert!(
        matches!(&m, Out::Snapshot { state, .. } if *state == json!({"size": 4})),
        "{m:?}"
    );
}

#[spectra_core::rt::test]
async fn config_shows_the_section_node_toml_names() {
    let audio = "name = \"audio\"\nneeds = [\"config@1\"]\nconfig = \"bar.audio\"\nprocess = \"qs\"\nalways = true";
    let r = start(
        &[audio],
        BTreeMap::new(),
        json!({"bar": {"audio": {"step": 0.1}}, "audio": {"no": 1}}),
    );
    let c = joined(&r, "audio").await;
    subscribe(&c, Some("audio"), "config@1");
    let m = recv(&c).await;
    assert!(
        matches!(&m, Out::Snapshot { state, .. } if *state == json!({"step": 0.1})),
        "{m:?}"
    );
}

#[spectra_core::rt::test]
async fn views_list_every_nodes_views() {
    let clock = "name = \"clock\"\nprocess = \"none\"\n[[views]]\nid = \"clock\"\nfile = \"Clock.qml\"\nfits = [\"bar\"]";
    let shell = "name = \"shell\"\nneeds = [\"views@1\"]\nprocess = \"qs\"\nalways = true";
    let r = start(&[clock, shell], BTreeMap::new(), json!({}));
    let c = joined(&r, "shell").await;
    subscribe(&c, Some("shell"), "views@1");
    let m = recv(&c).await;
    let Out::Snapshot { state, .. } = &m else {
        panic!("{m:?}")
    };
    assert_eq!(state["views"]["clock"]["node"], "clock");
    assert_eq!(state["views"]["clock"]["file"], "Clock.qml");
    assert_eq!(state["views"]["clock"]["dir"], "/nodes/x");
}

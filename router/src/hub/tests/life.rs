//! Lifecycle: need-driven starts, restart policies, the qs host.

use std::sync::Arc;
use std::sync::atomic::{AtomicU32, Ordering};

use super::*;

fn counting(starts: Arc<AtomicU32>, fail: bool) -> Factory {
    Arc::new(move |h: NodeHandle| {
        starts.fetch_add(1, Ordering::SeqCst);
        Box::pin(async move {
            h.publish("network@1", json!({"enabled": true, "current": null}));
            if fail {
                anyhow::bail!("boom");
            }
            while h.next().await.is_some() {}
            Ok(())
        })
    })
}

const DWIFI: &str = "name = \"wifi\"\nprovides = [\"network@1\"]\nprocess = \"daemon\"";

#[spectra_core::rt::test]
async fn need_driven_start_and_restart_policies() {
    let starts = Arc::new(AtomicU32::new(0));
    let f = BTreeMap::from([("wifi".to_string(), counting(starts.clone(), false))]);
    // Nobody needs it: not started.
    let r = start(&[DWIFI], f.clone(), json!({}));
    let obs = r.connect();
    obs.send(In::Graph);
    let Out::Graph { graph } = recv(&obs).await else {
        panic!()
    };
    assert_eq!(graph.nodes[0].status, "stopped");
    assert_eq!(starts.load(Ordering::SeqCst), 0);
    // `always` bar needs it: started, its state reaches the bar.
    let r = start(&[DWIFI, BAR], f, json!({}));
    let bar = joined(&r, "bar").await;
    subscribe(&bar, Some("bar"), "network@1");
    assert!(matches!(recv(&bar).await, Out::Snapshot { .. }));
    assert_eq!(starts.load(Ordering::SeqCst), 1);

    // never: failed until a reload; once: one more start.
    for (policy, want) in [("never", 1), ("once", 2)] {
        let starts = Arc::new(AtomicU32::new(0));
        let f = BTreeMap::from([("wifi".to_string(), counting(starts.clone(), true))]);
        let w = format!("{DWIFI}\nrestart = \"{policy}\"");
        let r = start(&[&w, BAR], f, json!({}));
        let obs = r.connect();
        spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
        obs.send(In::Graph);
        let Out::Graph { graph } = recv(&obs).await else {
            panic!()
        };
        let wifi = graph.nodes.iter().find(|n| n.name == "wifi").unwrap();
        assert_eq!(
            (wifi.status.as_str(), wifi.error.as_deref()),
            ("failed", Some("boom")),
            "{policy}"
        );
        assert_eq!(starts.load(Ordering::SeqCst), want, "{policy}");
        assert!(
            graph
                .absent
                .iter()
                .any(|a| a.node == "bar" && a.reason.contains("failed"))
        );
        r.reload(json!({}));
        spectra_core::rt::time::sleep(Duration::from_millis(50)).await;
        assert_eq!(
            starts.load(Ordering::SeqCst),
            want * 2,
            "{policy}: a reload starts it again"
        );
    }
}

#[spectra_core::rt::test]
async fn a_qs_host_is_told_what_to_start_and_stop() {
    let other = "name = \"iwd\"\nprovides = [\"network@1\"]\nprocess = \"qs\"";
    let r = start(
        &[WIFI, other, BAR],
        BTreeMap::new(),
        json!({"router": {"providers": {"network@1": "wifi"}}}),
    );
    let host = r.connect();
    host.send(In::Host {
        process: crate::manifest::Process::Qs,
    });
    let mut got = [recv(&host).await, recv(&host).await];
    got.sort_by_key(|o| format!("{o:?}"));
    assert!(matches!(&got[0], Out::Start { node, .. } if node == "bar"));
    assert!(
        matches!(&got[1], Out::Start { node, path } if node == "wifi" && path.as_ref().unwrap().ends_with("Node.qml"))
    );
    host.send(In::Register {
        node: "wifi".into(),
    });
    assert!(matches!(recv(&host).await, Out::Registered { .. }));
    // Another provider picked: wifi stops, iwd starts.
    r.reload(json!({"router": {"providers": {"network@1": "iwd"}}}));
    let mut got = [recv(&host).await, recv(&host).await];
    got.sort_by_key(|o| format!("{o:?}"));
    assert_eq!(
        got[0],
        Out::Start {
            node: "iwd".into(),
            path: Some("/nodes/x/Node.qml".into())
        }
    );
    assert_eq!(
        got[1],
        Out::Stop {
            node: "wifi".into()
        }
    );
}

//! Commands: only to needs, one result each, held args.

use super::*;
use crate::wire::Outcome;

#[spectra_core::rt::test]
async fn commands_go_only_to_needs_and_get_one_result() {
    let r = start(&[WIFI, BAR], BTreeMap::new(), json!({}));
    let wifi = joined(&r, "wifi").await;
    publish(&wifi, "wifi", json!({"enabled": false, "current": null}));
    let bar = joined(&r, "bar").await;
    let cmd = |id, name: &str, args: Value| In::Command {
        node: "bar".into(),
        contract: net(),
        id,
        name: name.into(),
        args,
        args_held: false,
        to: None,
        timeout_ms: Some(100),
    };
    bar.send(cmd(1, "set_enabled", json!({"on": true})));
    let Out::Command { id, name, from, .. } = recv(&wifi).await else {
        panic!("a command")
    };
    assert_eq!((name.as_str(), from.as_str()), ("set_enabled", "bar"));
    wifi.send(In::Result {
        node: "wifi".into(),
        id,
        outcome: Outcome::ok(),
    });
    assert_eq!(
        recv(&bar).await,
        Out::Result {
            id: 1,
            outcome: Outcome::ok()
        }
    );
    // Unknown command, bad args, timeout.
    bar.send(cmd(2, "fly", Value::Null));
    assert!(
        matches!(recv(&bar).await, Out::Result { id: 2, outcome } if outcome.error.as_deref().unwrap_or("").contains("no command"))
    );
    bar.send(cmd(3, "set_enabled", json!({"on": "yes"})));
    assert!(matches!(recv(&bar).await, Out::Result { id: 3, outcome } if !outcome.ok));
    bar.send(cmd(4, "scan", Value::Null));
    assert!(matches!(recv(&wifi).await, Out::Command { .. }));
    assert!(
        matches!(recv(&bar).await, Out::Result { id: 4, outcome } if outcome.error.as_deref().unwrap_or("").contains("within 100 ms"))
    );
    // Not in its needs.
    wifi.send(In::Command {
        node: "wifi".into(),
        contract: net(),
        id: 5,
        name: "scan".into(),
        args: Value::Null,
        args_held: false,
        to: None,
        timeout_ms: None,
    });
    assert!(
        matches!(recv(&wifi).await, Out::Result { id: 5, outcome } if outcome.error.as_deref().unwrap_or("").contains("not in wifi's needs"))
    );
    // The provider leaves with a command open.
    bar.send(cmd(6, "scan", Value::Null));
    assert!(matches!(recv(&wifi).await, Out::Command { .. }));
    drop(wifi);
    assert!(
        matches!(recv(&bar).await, Out::Result { id: 6, outcome } if outcome.error.as_deref().unwrap_or("").contains("stopped"))
    );
}

/// Held args: a provider on the sender's own connection gets the command
/// without them (the router never sees them); elsewhere the router asks.
#[spectra_core::rt::test]
async fn held_args_stay_with_a_provider_on_the_same_connection() {
    let r = start(&[WIFI, BAR], BTreeMap::new(), json!({}));
    let held = |id, args: Value, args_held| In::Command {
        node: "bar".into(),
        contract: net(),
        id,
        name: "set_enabled".into(),
        args,
        args_held,
        to: None,
        timeout_ms: None,
    };
    let obs = r.connect();
    subscribe(&obs, None, "network@1");
    assert!(matches!(recv(&obs).await, Out::Absent { .. }));
    {
        // One connection for both, as the shell's qs.
        let qs = joined(&r, "wifi").await;
        qs.send(In::Register { node: "bar".into() });
        assert!(matches!(recv(&qs).await, Out::Registered { .. }));
        publish(&qs, "wifi", json!({"enabled": false, "current": null}));
        assert!(matches!(recv(&obs).await, Out::Snapshot { .. }));
        qs.send(held(7, Value::Null, true));
        let Out::Command { args, args_of, .. } = recv(&qs).await else {
            panic!("a command")
        };
        assert_eq!((args, args_of), (Value::Null, Some(7)));
        assert_eq!(
            recv(&obs).await,
            Out::Called {
                contract: net(),
                name: "set_enabled".into(),
                from: "bar".into(),
                to: "wifi".into(),
            }
        );
    }
    // Apart: asked for, then delivered as usual.
    let wifi = joined(&r, "wifi").await;
    publish(&wifi, "wifi", json!({"enabled": false, "current": null}));
    let bar = joined(&r, "bar").await;
    bar.send(held(8, Value::Null, true));
    assert_eq!(recv(&bar).await, Out::SendArgs { id: 8 });
    bar.send(held(8, json!({"on": true}), false));
    let Out::Command { args, args_of, .. } = recv(&wifi).await else {
        panic!("a command")
    };
    assert_eq!((args, args_of), (json!({"on": true}), None));
}

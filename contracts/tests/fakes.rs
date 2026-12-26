//! Every fake fits its contract and passes the provider suite.

use spectra_contracts::{all, fake, suite};
use spectra_router::{check, patch};

#[test]
fn every_fake_state_patch_and_event_fits_the_schema() {
    for e in all() {
        assert!(!e.fakes.is_empty(), "{}: no fakes", e.spec.id);
        check::validate(&e.spec.state, &e.empty)
            .unwrap_or_else(|err| panic!("{} empty: {err}", e.spec.id));
        for f in &e.fakes {
            let at = format!("{} fake {}", e.spec.id, f.name);
            check::validate(&e.spec.state, &f.state).unwrap_or_else(|err| panic!("{at}: {err}"));
            for (cmd, r) in &f.on {
                assert!(e.spec.commands.contains(cmd), "{at}: no command {cmd}");
                if let Some(p) = &r.patch {
                    let mut s = f.state.clone();
                    patch::merge(&mut s, p);
                    check::validate(&e.spec.state, &s)
                        .unwrap_or_else(|err| panic!("{at} {cmd}: {err}"));
                }
                if let Some(ev) = &r.event {
                    let msg = serde_json::json!({"name": ev.name, "data": ev.data});
                    check::validate(&e.spec.event, &msg)
                        .unwrap_or_else(|err| panic!("{at} {cmd}: {err}"));
                }
            }
        }
    }
}

#[spectra_core::rt::test]
async fn every_fake_passes_the_suite() {
    for e in all() {
        let id: &'static str = Box::leak(e.spec.id.to_string().into_boxed_str());
        for f in &e.fakes {
            suite::check(&e, fake::factory(id, f.clone()))
                .await
                .unwrap_or_else(|err| panic!("{id} fake {}: {err}", f.name));
        }
    }
}

#[spectra_core::rt::test]
async fn the_suite_catches_a_provider_that_never_answers() {
    let e = all()
        .into_iter()
        .find(|e| e.spec.id.to_string() == "radios@1")
        .unwrap();
    let state = e.fakes[0].state.clone();
    let mute: spectra_router::Factory = std::sync::Arc::new(move |h| {
        let state = state.clone();
        Box::pin(async move {
            h.publish("radios@1", state);
            while h.next().await.is_some() {}
            Ok(())
        })
    });
    let err = suite::check(&e, mute).await.unwrap_err();
    assert!(err.contains("block"), "{err}");
}

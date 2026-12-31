//! The state a client gets before any feature published: every part's
//! default, as the features give them. Compared as JSON values: the shell
//! reads keys, never their order.

use spectra::features;
use spectra_core::protocol::{ServerMsg, State};

#[test]
fn default_state_is_the_golden_one() {
    let mut st = State::default();
    st.apply(&features::defaults(
        &features::list(Default::default()).unwrap(),
    ));
    let got = serde_json::to_value(ServerMsg::State(st)).unwrap();
    // A new part: SPECTRA_BLESS=1 rewrites the fixture (check the diff).
    if std::env::var_os("SPECTRA_BLESS").is_some() {
        let path = concat!(
            env!("CARGO_MANIFEST_DIR"),
            "/tests/fixtures/state-default.json"
        );
        std::fs::write(path, format!("{got}\n")).unwrap();
        return;
    }
    let want: serde_json::Value =
        serde_json::from_str(include_str!("fixtures/state-default.json")).unwrap();
    assert_eq!(got, want);
}

/// Each part is one key of the state: two parts under one key overwrite
/// each other, whichever published last.
#[test]
fn no_two_parts_share_a_key() {
    let mut seen = std::collections::BTreeSet::new();
    for f in features::list(Default::default()).unwrap() {
        for s in f.defaults() {
            assert!(
                seen.insert(s.key()),
                "two parts are state.{} ({} has the second)",
                s.key(),
                f.name()
            );
        }
    }
}

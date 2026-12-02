//! Every scroll view uses the shared wheel behaviour (091): the kit's
//! `spectra-lint`; a view that keeps Qt's wheel is a `scroll` line in
//! tools/arch-allow.txt, with its reason.

use std::path::{Path, PathBuf};

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../..")
}

#[test]
fn scroll_views_use_wheel_scroll() {
    let r = root();
    assert!(
        spectra_lint::walk::qml(&r).len() > 100,
        "found too few QML files"
    );
    let allow = spectra_lint::allow::Allow::read(&r);
    spectra_lint::assert_clean(spectra_lint::scroll::check(&r, &allow), "");
}

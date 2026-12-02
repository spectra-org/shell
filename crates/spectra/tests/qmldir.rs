//! Every directory a QML file imports with `import "<dir>"` has a complete
//! qmldir (Quickshell's `qs:@` URLs need it): the kit's `spectra-lint`.

use std::path::{Path, PathBuf};

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../..")
}

#[test]
fn imported_directories_have_a_complete_qmldir() {
    spectra_lint::assert_clean(
        spectra_lint::qmldir::check(&root()),
        "add the missing types to the directory's qmldir:",
    );
}

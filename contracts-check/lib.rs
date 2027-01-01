//! Static checks of the shipped QML (196, 198): a node uses only the
//! contracts it declares (`uses`), its views keep to design@1 (`design`), and
//! a design's own views replace real ones (`overrides`). `crates/spectra`'s
//! graph test runs them.

pub mod design;
pub mod overrides;
pub mod uses;

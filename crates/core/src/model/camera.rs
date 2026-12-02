use serde::{Deserialize, Serialize};

/// Which apps have a camera open: process names only, never window titles
/// (009). `watching`: the daemon looks (a bar shows the privacy entry).
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Camera {
    pub watching: bool,
    pub apps: Vec<String>,
}

crate::part!(Camera = "camera");

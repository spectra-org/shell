//! The small operation enums some client messages carry.

use serde::{Deserialize, Serialize};

/// What a `wallpaper_sets` message does.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum SetOp {
    Apply,
    Save,
    Delete,
    Next,
    Previous,
    Random,
}

/// What a `nextcloud` message does.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum NextcloudOp {
    SignIn,
}

/// What a `privacy_override` message does.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum PrivacyOp {
    Status,
    Show,
    Hide,
    Reset,
}

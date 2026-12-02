//! The reactions as config data: `[reactions]`, `[modes.<name>]` and
//! `[[rules]]` (127). Typed for the schema; read leniently (`Raw`) so one
//! bad entry is a warning, not a broken config.

mod action;
mod cond;
mod random;
mod raw;
mod share;
mod time;

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};
use serde_json::Value;

pub use action::{Action, Command, Trigger};
pub use cond::{Clock, Cond, Weekday};
pub use random::Random;
pub use raw::Raw;
pub use share::{Privacy, ShareItem, SharePrivacy, WindowShares};
pub use time::{Endpoint, Sun};

/// `[reactions]`.
#[derive(Clone, Debug, Deserialize, Serialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct Reactions {
    /// The shipped modes in use: `gaming`, `sharing`, `locked`. A
    /// `[modes.<name>]` of the same name changes a preset key by key.
    pub presets: Vec<String>,
    /// `"lat,lon"` in degrees, for `sunrise`/`sunset` in time windows;
    /// computed on this machine, never looked up. Unset: sun times are
    /// a config error.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub location: Option<String>,
}

impl Default for Reactions {
    fn default() -> Self {
        Self {
            presets: crate::presets::NAMES
                .iter()
                .map(|s| s.to_string())
                .collect(),
            location: None,
        }
    }
}

/// `[modes.<name>]`: a mode is on while `active_while` holds (or by hand)
/// and holds its `set` settings while on.
#[derive(Clone, Debug, Deserialize, Serialize, PartialEq, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct ModeDef {
    /// Shown in the settings view and the log.
    pub label: Option<String>,
    /// A Material Symbols name.
    pub icon: Option<String>,
    /// When modes set the same setting, the higher priority wins; equal:
    /// the mode defined later. Presets: sharing 100, locked 90, gaming 10.
    pub priority: i32,
    /// `spectra mode <name> on|off|auto` may switch it.
    pub manual: bool,
    /// Not listed in `state.modes` (a helper mode such as the sharing
    /// preset's `privacy`); rules and `explain` still see it.
    pub hidden: bool,
    /// On while this holds; unset: only by hand or by rules.
    pub active_while: Option<Cond>,
    /// The condition must hold this long before the mode starts, in ms.
    #[schemars(range(max = 3_600_000))]
    pub start_after_ms: u32,
    /// The condition must be gone this long before the mode stops, in ms.
    #[schemars(range(max = 3_600_000))]
    pub stop_after_ms: u32,
    /// Settings held while on (`"<feature>.<name>" = value`).
    pub set: BTreeMap<String, Value>,
    /// Run in order when the mode starts.
    pub on_start: Vec<Action>,
    /// Run in order when the mode stops.
    pub on_stop: Vec<Action>,
}

impl Default for ModeDef {
    fn default() -> Self {
        Self {
            label: None,
            icon: None,
            priority: 0,
            manual: true,
            hidden: false,
            active_while: None,
            start_after_ms: 0,
            stop_after_ms: 0,
            set: BTreeMap::new(),
            on_start: Vec::new(),
            on_stop: Vec::new(),
        }
    }
}

/// `[[rules]]`: when `on` fires and every `when` holds, run `then` in order.
#[derive(Clone, Debug, Deserialize, Serialize, PartialEq, schemars::JsonSchema)]
#[serde(deny_unknown_fields)]
pub struct Rule {
    /// Unique; the rule's id in the log and in `spectra rules explain`.
    pub name: String,
    #[serde(default = "yes")]
    pub enable: bool,
    /// The event it starts on: `"daemon.start"`, `{ "mode.start" = "meeting" }` …
    pub on: Trigger,
    /// Conditions that must all hold when it fires.
    #[serde(default)]
    pub when: Vec<Cond>,
    /// What it does, in order.
    pub then: Vec<Action>,
    /// Fire once the trigger has been quiet this long, in ms.
    #[serde(default)]
    #[schemars(range(max = 3_600_000))]
    pub debounce_ms: u32,
    /// Fire at most once in this long, in ms.
    #[serde(default)]
    #[schemars(range(max = 86_400_000))]
    pub cooldown_ms: u32,
}

fn yes() -> bool {
    true
}

/// A value's one key and its value (`{ "media.pause" = { … } }`).
pub(crate) fn one_key(v: &Value, what: &str) -> Result<(String, Value), String> {
    match v {
        Value::String(s) => Ok((s.clone(), Value::Null)),
        Value::Object(m) if m.len() == 1 => {
            let (k, v) = m.iter().next().expect("one key");
            Ok((k.clone(), v.clone()))
        }
        _ => Err(format!(
            "a {what} is a kind name or a table with one key, got {v}"
        )),
    }
}

/// `{ kind = params }`, or the bare kind when it has no params.
pub(crate) fn kind_value(kind: &str, params: &Value) -> Value {
    if params.is_null() {
        Value::String(kind.into())
    } else {
        serde_json::json!({ kind: params })
    }
}

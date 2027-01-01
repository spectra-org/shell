//! `workspaces@1`: the compositor's monitors and workspaces, each workspace's
//! windows by app and glyph (never a title, 009); focus, scroll and the
//! special workspaces.

use serde::{Deserialize, Serialize};
use spectra_router::contract::Never;
use spectra_router::{Contract, Kind};

pub struct Workspaces;

impl Contract for Workspaces {
    const ID: &'static str = "workspaces@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "The monitors (the workspace each shows, the open special workspace), every workspace and its windows by app and glyph; focus or scroll a monitor's workspace, toggle a special workspace.";
    type State = State;
    type Command = Command;
    type Event = Never;
}

/// Empty while no compositor answers.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// The monitors, by name.
    pub monitors: Vec<Monitor>,
    /// Every workspace, regular and special, by id.
    pub workspaces: Vec<Workspace>,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Monitor {
    /// Its connector (`DP-1`, `eDP-1`).
    pub name: String,
    /// The id of the regular workspace it shows; 0 none.
    pub active: i64,
    /// The special workspace open on it, without `special:`; "" none.
    pub special: String,
    /// It has the keyboard focus.
    pub focused: bool,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Workspace {
    /// The compositor's id; regular ones are positive, a special one's is
    /// negative and not unique (Hyprland gives them none): match specials by
    /// name.
    pub id: i64,
    /// Its name: a regular one's is usually its number, a special one's is
    /// `special:<name>`.
    pub name: String,
    /// The monitor it is on; "" none.
    pub monitor: String,
    /// A special workspace (a scratchpad shown over a monitor).
    pub special: bool,
    /// A window on it asks for attention.
    pub urgent: bool,
    /// Its windows, in the order they opened.
    pub windows: Vec<Window>,
}

/// A window by its app only: the title never leaves the provider (009).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Window {
    /// The app id (Wayland), else the compositor's class.
    pub app: String,
    /// A Material Symbols glyph for the app (its desktop entry's category;
    /// Spectra's own windows by what they show).
    pub icon: String,
    /// It has the keyboard focus.
    pub focused: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Shows the regular workspace `id` on `monitor` (made if it does not
    /// exist) and focuses that monitor.
    Focus { monitor: String, id: i64 },
    /// Moves `monitor` `steps` workspaces on (negative: back), empty ones
    /// included, and focuses it.
    Scroll { monitor: String, steps: i32 },
    /// Opens or closes the special workspace `name` on `monitor` ("": the
    /// one open there).
    ToggleSpecial { monitor: String, name: String },
}

pub const FAKES: &[(&str, &str)] = &[
    ("desk", include_str!("fakes/desk.json")),
    ("dual", include_str!("fakes/dual.json")),
    ("none", include_str!("fakes/none.json")),
];

#[cfg(test)]
mod tests {
    use super::*;

    /// A window is its app, glyph and focus: nothing that could be a title
    /// (009). A new field here needs that thought first.
    #[test]
    fn a_window_carries_no_title() {
        let w = serde_json::to_value(Window::default()).unwrap();
        let mut keys: Vec<_> = w.as_object().unwrap().keys().cloned().collect();
        keys.sort();
        assert_eq!(keys, ["app", "focused", "icon"]);
    }
}

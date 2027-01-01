//! `indicator@1`: the simple bar items (audio, Wi-Fi, …). Every provider
//! publishes its items; the design draws them all the same way.

use serde::{Deserialize, Serialize};
use spectra_router::contract::Never;
use spectra_router::{Contract, Kind};

pub struct Indicator;

impl Contract for Indicator {
    const ID: &'static str = "indicator@1";
    const KIND: Kind = Kind::Many;
    const ABOUT: &'static str = "The simple bar items: a glyph with its tone, label, level and choices, the popout its node ships, and the actions a click or the wheel runs.";
    type State = State;
    type Command = Command;
    type Event = Never;
}

/// One provider's items.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    pub items: Vec<Item>,
}

/// One item; a bar names it by `id` in its entries.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Item {
    pub id: String,
    /// A Material Symbols name.
    pub icon: String,
    /// Never draw the glyph filled (a filled one is a solid block).
    pub outline: bool,
    /// A short value (a volume, a count); empty for none.
    pub label: String,
    /// The accessible name: what the item says in words.
    pub tooltip: String,
    /// A small mark on the glyph (a count); empty for none.
    pub badge: String,
    pub tone: Tone,
    /// A battery's state, for a design that colours it beyond `tone`.
    #[serde(default)]
    pub charge: Charge,
    /// Something is under way (connecting): the glyph pulses.
    pub busy: bool,
    /// A level from 0 to 1 a look may draw (a ring, a line); null for none.
    #[schemars(range(min = 0.0, max = 1.0))]
    pub level: Option<f64>,
    /// The glyph for a look that shows `label` as the value (a speaker by
    /// volume); empty: `icon`.
    pub level_icon: String,
    /// What the item switches between (the outputs); one active.
    pub choices: Vec<Choice>,
    /// The popout: the id of a view the node ships (view@1, fits `popout`),
    /// or a QML file relative to its folder (ends in `.qml`); empty for none.
    /// The bar loads it with `cfg` (its table for the item) and `popouts`
    /// (its popout state, for keeping the popout open).
    pub popout: String,
    /// The default actions; a bar's own config may name others.
    pub actions: Actions,
    /// The look the provider suggests; a design or the bar's config may draw
    /// another. `value`: a reading, its glyph over `label` (the weather).
    /// Empty: the design's choice.
    #[serde(default)]
    pub look: String,
}

/// How the glyph reads.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Tone {
    /// Present, nothing to tell.
    #[default]
    Normal,
    /// On and in use (connected, playing).
    Active,
    /// Works, but not fully (a captive portal).
    Warn,
    /// Needs attention (muted).
    Urgent,
    /// Switched off: dimmed, still there.
    Off,
}

/// How a battery item reads.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Charge {
    /// Not a battery, or nothing to mark.
    #[default]
    None,
    Charging,
    /// Running low.
    Low,
    /// Nearly empty: marked strongly.
    Critical,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Choice {
    pub id: String,
    pub icon: String,
    pub outline: bool,
    pub label: String,
    pub active: bool,
}

/// Action names the provider runs (`act`); `popout` and `none` are the
/// host's own. Empty: none.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Actions {
    /// A click.
    pub primary: String,
    /// A middle click.
    pub secondary: String,
    /// The wheel.
    pub scroll: String,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// Runs `action` on item `id`: `dir` is the wheel's direction (1 up,
    /// -1 down, 0 for a click), `choice` a picked choice's id (else empty).
    Act {
        id: String,
        action: String,
        dir: i32,
        choice: String,
    },
}

pub const FAKES: &[(&str, &str)] = &[
    ("audio", include_str!("fakes/audio.json")),
    ("battery", include_str!("fakes/battery.json")),
    (
        "battery-charging",
        include_str!("fakes/battery-charging.json"),
    ),
    (
        "battery-critical",
        include_str!("fakes/battery-critical.json"),
    ),
    ("audio-muted", include_str!("fakes/audio-muted.json")),
    ("wifi", include_str!("fakes/wifi.json")),
    (
        "wifi-connecting",
        include_str!("fakes/wifi-connecting.json"),
    ),
    ("weather", include_str!("fakes/weather.json")),
    ("empty", include_str!("fakes/empty.json")),
];

//! `tray@1`: the tray items (StatusNotifierItem) as the bar's tray view
//! draws them. Their menus stay in qs (the view reads the item's menu there):
//! no menu entry or tooltip passes the daemon.

use serde::{Deserialize, Serialize};
use spectra_router::contract::Never;
use spectra_router::{Contract, Kind};

pub struct Tray;

impl Contract for Tray {
    const ID: &'static str = "tray@1";
    const KIND: Kind = Kind::Single;
    const ABOUT: &'static str = "The tray items (StatusNotifierItem): id, name, icon and status, what groups them (their desktop categories, the groups set by hand); activate, secondary activate, scroll, place in a group.";
    type State = State;
    type Command = Command;
    type Event = Never;
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct State {
    /// Every item, in the tray's order, passive ones too.
    pub items: Vec<Item>,
    /// The groups set by hand (state dir, `tray-groups.json`).
    pub placed: Vec<Placement>,
}

/// One item.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Item {
    /// What commands take: the id, numbered (`#2` …) when items share one.
    pub key: String,
    /// The app's StatusNotifierItem id (not stable across runs for some).
    pub id: String,
    /// The app's name (SNI Title); may be empty.
    pub title: String,
    /// An icon URL only this qs resolves (`image://…`), or a data URL.
    pub icon: String,
    pub status: Status,
    /// It has a menu (the view opens it).
    pub has_menu: bool,
    /// A click opens its menu; there is nothing to activate.
    pub only_menu: bool,
    /// The desktop categories of the app the item belongs to, for groups
    /// with `categories`.
    pub categories: Vec<String>,
}

#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum Status {
    /// Nothing to show: hidden.
    Passive,
    #[default]
    Active,
    Attention,
}

/// A group set by hand.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct Placement {
    /// The app key (a normalised id).
    pub app: String,
    /// The group's name; empty: in no group.
    pub group: String,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(tag = "name", content = "args", rename_all = "snake_case")]
pub enum Command {
    /// The item's primary action (a left click).
    Activate { item: String },
    /// Its secondary action (a middle click).
    Secondary { item: String },
    /// The wheel over it: `delta` as Qt's angle delta.
    Scroll {
        item: String,
        delta: i32,
        horizontal: bool,
    },
    /// Put the app of tray id `id` into the group `group` (empty: none),
    /// over what the config says.
    Place { id: String, group: String },
    /// Back to what the config says for tray id `id`.
    Forget { id: String },
}

pub const FAKES: &[(&str, &str)] = &[
    ("empty", include_str!("fakes/empty.json")),
    ("groups", include_str!("fakes/groups.json")),
    ("icons", include_str!("fakes/icons.json")),
    ("yours", include_str!("fakes/yours.json")),
];

/// The files the fakes name as `"asset:<file>"` (their icons).
pub const FAKE_ASSETS: &[(&str, &str)] = &[
    ("bitwarden.svg", include_str!("fakes/icons/bitwarden.svg")),
    ("check.svg", include_str!("fakes/icons/check.svg")),
    ("chrome.svg", include_str!("fakes/icons/chrome.svg")),
    ("discord.svg", include_str!("fakes/icons/discord.svg")),
    ("display.svg", include_str!("fakes/icons/display.svg")),
    ("element.svg", include_str!("fakes/icons/element.svg")),
    ("nextcloud.svg", include_str!("fakes/icons/nextcloud.svg")),
    ("signal.svg", include_str!("fakes/icons/signal.svg")),
    ("status.svg", include_str!("fakes/icons/status.svg")),
    ("steam.svg", include_str!("fakes/icons/steam.svg")),
    ("teams.svg", include_str!("fakes/icons/teams.svg")),
    (
        "tile-discord.svg",
        include_str!("fakes/icons/tile-discord.svg"),
    ),
    (
        "tile-idle-app.svg",
        include_str!("fakes/icons/tile-idle-app.svg"),
    ),
    (
        "tile-kdeconnect.svg",
        include_str!("fakes/icons/tile-kdeconnect.svg"),
    ),
    (
        "tile-nextcloud.svg",
        include_str!("fakes/icons/tile-nextcloud.svg"),
    ),
    ("tile-power.svg", include_str!("fakes/icons/tile-power.svg")),
    (
        "tile-syncthing.svg",
        include_str!("fakes/icons/tile-syncthing.svg"),
    ),
    ("tile-teams.svg", include_str!("fakes/icons/tile-teams.svg")),
    ("tile-vpn.svg", include_str!("fakes/icons/tile-vpn.svg")),
    ("vesktop.svg", include_str!("fakes/icons/vesktop.svg")),
    ("vpn.svg", include_str!("fakes/icons/vpn.svg")),
    ("whatsapp.svg", include_str!("fakes/icons/whatsapp.svg")),
];

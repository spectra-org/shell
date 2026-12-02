use serde::{Deserialize, Serialize};

/// A group of tray icons in the bar.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct TrayGroup {
    /// The group's name (optional).
    pub name: Option<String>,
    /// Tray items, in this order. Each entry is an app name or desktop
    /// file id ("signal-desktop", "vesktop", "com.rtosta.zapzap"; compared
    /// without case, ".desktop", "-desktop" or Electron's
    /// "_status_icon_<n>"), a glob over the tray id and title ("chrome*"),
    /// or an exact tray id (right-click a tray icon to see it). An item
    /// goes to the first group naming it; "Move to group" in its menu
    /// overrides this while `move_menu` is on (kept in the state dir, not here).
    pub items: Vec<String>,
    /// freedesktop desktop-file Categories ("InstantMessaging",
    /// "Network", "AudioVideo", …; case matters). After `items`, a tray
    /// item whose desktop file lists one of them joins this group. The
    /// desktop file is found by the item's id or title (same
    /// normalisation as `items`) against the file's name,
    /// `StartupWMClass`, `Exec` program or `Name`. Items no group takes
    /// stay in the rest, as without it. One category in one group only.
    pub categories: Vec<String>,
    /// Folded behind a chevron that opens it in place.
    pub collapsed: bool,
}

/// How tray groups are drawn: own pill each, or one pill with dividers.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum TrayLook {
    #[default]
    Pills,
    Divider,
}

/// How a tray menu's submenu opens: over the list with a title, or inline.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum TraySubmenu {
    #[default]
    Title,
    Inline,
}

/// What a tray menu entry's icon shows: a theme glyph, the app's icon
/// in one colour, or the app's icon as sent.
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum TrayMenuIcons {
    #[default]
    Glyphs,
    Tint,
    App,
}

/// How a tray icon is tinted: the whole icon in the theme accent
/// nearest its main hue (accent), in the theme's primary colour for
/// every icon (primary), in one of the theme's own accents picked far
/// apart in hue (spread, see `spread_by`), in one muted colour
/// (shade), light and dark detail kept; or not at all (none: every bar
/// and menu icon exactly as the app ships it).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, schemars::JsonSchema)]
#[serde(rename_all = "lowercase")]
pub enum TrayTint {
    None,
    Accent,
    Shade,
    Primary,
    #[default]
    Spread,
}

impl<'de> Deserialize<'de> for TrayTint {
    fn deserialize<D: serde::Deserializer<'de>>(d: D) -> Result<Self, D::Error> {
        const ALL: &[&str] = &["none", "accent", "shade", "primary", "spread"];
        Ok(match String::deserialize(d)?.as_str() {
            "none" => Self::None,
            "accent" => Self::Accent,
            "shade" => Self::Shade,
            "primary" => Self::Primary,
            "spread" => Self::Spread,
            // Removed (126): spread does the same, better.
            "palette" => {
                return Err(serde::de::Error::custom(
                    "tint = \"palette\" was removed: use \"spread\" (each icon in the theme colour nearest its own hue)",
                ));
            }
            other => return Err(serde::de::Error::unknown_variant(other, ALL)),
        })
    }
}

/// Which spread colour a tray icon gets (`tint = "spread"`): the one
/// nearest the icon's own main hue, grey icons the primary (hue), or a
/// stable pick per app, apps apart while colours last (app).
#[derive(
    Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize, schemars::JsonSchema,
)]
#[serde(rename_all = "lowercase")]
pub enum TraySpreadBy {
    #[default]
    Hue,
    App,
}

/// The bar's tray entry.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, schemars::JsonSchema)]
#[serde(default, deny_unknown_fields)]
pub struct BarTray {
    /// Tray groups, in order; items in no group follow as one more group.
    pub groups: Vec<TrayGroup>,
    /// The items in no group are folded behind a chevron.
    pub rest_collapsed: bool,
    pub look: TrayLook,
    pub submenu: TraySubmenu,
    pub menu_icons: TrayMenuIcons,
    /// Tray icons in the bar drawn in one theme colour.
    pub recolour: bool,
    /// How menu and bar icons are tinted.
    pub tint: TrayTint,
    /// How much of the accent a tinted icon gets, 0.0-1.0: 1.0 the
    /// full accent, lower closer to the bar's muted icon colour.
    #[schemars(range(min = 0.0, max = 1.0))]
    pub tint_strength: f64,
    /// "Move to group" in a tray item's right-click menu, remembered in the
    /// state dir. Off: the menu shows only the tray id, and groups picked
    /// there before are set aside (kept, not used), so `groups` applies.
    pub move_menu: bool,
    /// With `tint = "spread"`: which of the spread colours an icon gets.
    pub spread_by: TraySpreadBy,
}

impl Default for BarTray {
    fn default() -> Self {
        Self {
            groups: Vec::new(),
            rest_collapsed: false,
            look: TrayLook::default(),
            submenu: TraySubmenu::default(),
            menu_icons: TrayMenuIcons::default(),
            recolour: true,
            tint: TrayTint::default(),
            tint_strength: 0.6,
            move_menu: false,
            spread_by: TraySpreadBy::default(),
        }
    }
}

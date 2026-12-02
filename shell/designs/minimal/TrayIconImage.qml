import QtQuick
import "../../core"
import "../../modules/bar"
import "blocks"
import "spreadColours.js" as SpreadColours

// A tray app's icon, the one path for the bar's tray icons and the
// tray menus: the same tint (`[bar.tray] tint`) and the same target
// colour (Look.trayTintColor) everywhere. Visuals only.
//   source:  the icon URL
//   size:    pixel size (use Look sizes)
//   tinted:  recolour to the theme (bar: `recolour`; menus: menu_icons
//            "tint", and "glyphs" when no glyph matches)
//   tint:    "accent" | "primary" | "spread" | "shade" | "none" (as sent)
//   strength: tint_strength, 0-1 (accent)
//   spreadBy: spread_by, "hue" | "app"
//   trayItem, trayItems: spread by app: the app the icon belongs to and the
//            tray's items (null: the live tray), so its bar icon and menu agree
TintIcon {
    property string tint: "spread"
    property var trayItem: null
    property var trayItems: null

    mode: tint
    colour: Look.trayTintColor
    spread: tint === "spread" ? SpreadColours.colours(Theme) : []
    slot: tint === "spread" && spreadBy === "app" ? Tray.spreadSlot(trayItem, spread.length, trayItems) : 0
}

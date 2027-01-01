import QtQuick
import Spectra.Design
import Spectra.Design.Minimal
import "spreadColours.js" as SpreadColours
import "traySpread.js" as Spread
import "trayMatch.js" as Match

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
//   trayItem, trayItems: spread by app: the item the icon belongs to and all
//            of them, so its bar icon and menu agree
TintIcon {
    property string tint: "spread"
    property var trayItem: null
    property var trayItems: []

    function appSlot(n: int): int {
        const keys = (trayItems ?? []).map(i => Match.appKey(i?.id ?? ""));
        return Spread.slots(keys, n)[Match.appKey(trayItem?.id ?? "")] ?? 0;
    }

    mode: tint
    colour: Look.trayTintColor
    spread: tint === "spread" ? SpreadColours.colours(Theme) : []
    slot: tint === "spread" && spreadBy === "app" ? appSlot(spread.length) : 0
}

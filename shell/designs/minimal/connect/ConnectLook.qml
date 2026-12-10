pragma Singleton

import QtQuick
import "../../../core"
import "../../../modules/connect/connect.js" as P
import ".."

// The phone's glyphs and tones (170), shared by the bar entry, the popout,
// the lock row and the launcher: the glyph by state, low in peach,
// charging in primary, away in outline.
QtObject {
    function glyph(d: var): string {
        if (!d || !d.reachable)
            return "mobile_off";
        return P.charging(d) ? "mobile_charge" : "smartphone";
    }

    // The bar glyph's and the level line's tone.
    function tone(d: var): color {
        if (!d || !d.reachable)
            return Theme.outline;
        if (P.charging(d))
            return Theme.primary;
        return P.low(d) ? Theme.peach : Theme.onSurfaceVariant;
    }

    // The charge number's tone.
    function numberTone(d: var): color {
        if (!d || !d.reachable)
            return Theme.outline;
        return P.low(d) ? Theme.peach : Theme.onSurface;
    }

    // The bar's dot: a pairing request (yellow), else unread messages on
    // the main phone (primary); "" none.
    function dot(info: var): string {
        if (P.anyAsking(info))
            return "yellow";
        return (P.main(info)?.unread ?? 0) > 0 ? "primary" : "";
    }
}

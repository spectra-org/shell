pragma Singleton

import QtQuick
import "../../../core"
import "../../../modules/connect/connect.js" as P
import ".."

// The devices' tones (170, 175), shared by the bar entry, the menu, the lock
// row and the launcher: low in peach, charging in primary, away in outline.
QtObject {
    function glyph(d: var): string {
        return P.glyph(d);
    }

    // A glyph's and the level line's tone.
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

    function dotColor(dot: string): color {
        return dot === "yellow" ? Theme.yellow : Theme.primary;
    }
}

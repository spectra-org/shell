pragma Singleton

import Quickshell
import QtQuick

// The design's words for a battery state in power@1's shape. The glyph and
// the level are power@1's (`glyph`, `level`: crates/power/src/node/battery.rs).
Singleton {
    // "charging" | "discharging" | "full" | "pending" (on AC, held by a
    // charge limit) | "unknown"
    function charging(p: var): bool {
        return (p?.charge ?? "") === "charging";
    }

    // "3 h 12 min", "1 h 05 min", "38 min"; "" for 0 (unknown).
    function formatTime(s: int): string {
        if (s <= 0)
            return "";
        const m = Math.max(1, Math.round(s / 60));
        const h = Math.floor(m / 60);
        const r = m % 60;
        if (h === 0)
            return r + " min";
        return h + " h " + (r < 10 ? "0" : "") + r + " min";
    }
}

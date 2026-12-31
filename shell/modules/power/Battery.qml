pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// What the designs share about batteries, and battery mode (166, from the
// daemon's state.power). The *Of(p) functions take a battery state in
// power@1's shape ({percent, charge, onBattery, low, critical}).
Singleton {
    id: root

    // Battery mode (166): on the battery, motion calms down (long
    // animations shortened, pulsing dots held still).
    readonly property bool batteryMode: Daemon.state?.power?.battery_mode ?? false

    // "charging" | "discharging" | "full" | "pending" (on AC, held by a
    // charge limit) | "unknown"
    function charging(p: var): bool {
        return (p?.charge ?? "") === "charging";
    }

    // "critical" | "low" | "normal"; low and critical only on the battery.
    function levelOf(p: var): string {
        if (!(p?.onBattery ?? false))
            return "normal";
        const pc = p.percent ?? 0;
        if (pc <= (p.critical ?? 5))
            return "critical";
        if (pc <= (p.low ?? 15))
            return "low";
        return "normal";
    }

    // The Material Symbols glyph: the fill level in seven steps, the
    // charging ones while charging, `power` on AC when not charging. The
    // bar's item has the same rule (crates/power/src/node/item.rs).
    function glyphOf(p: var): string {
        const pc = p?.percent ?? 0;
        if (charging(p))
            return pc >= 95 ? "battery_charging_full" : pc >= 80 ? "battery_charging_80" : pc >= 60 ? "battery_charging_60" : pc >= 50 ? "battery_charging_50" : pc >= 30 ? "battery_charging_30" : "battery_charging_20";
        if (!(p?.onBattery ?? false))
            return "power";
        if (levelOf(p) === "critical")
            return "battery_alert";
        if (pc >= 95)
            return "battery_full";
        return "battery_" + Math.min(6, Math.floor(pc / 100 * 7)) + "_bar";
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

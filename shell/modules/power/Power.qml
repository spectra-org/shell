pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// The laptop battery and the power profile, from the daemon (state.power).
// Data only. The *Of(p) functions take a power state ({percent, charge,
// on_battery, low, critical, ...}) so a design can show another one (the
// gallery's); the properties are the live state through them.
Singleton {
    id: root

    readonly property var info: Daemon.state?.power ?? null

    readonly property bool present: info?.present ?? false
    readonly property int percent: info?.percent ?? 0
    // "charging" | "discharging" | "full" | "pending" (on AC, held by a
    // charge limit) | "unknown"
    readonly property string charge: info?.charge ?? "unknown"
    readonly property bool onBattery: info?.on_battery ?? false
    // Seconds to empty (discharging) or to full (charging); 0 unknown.
    readonly property int timeLeft: info?.time_left_s ?? 0
    readonly property string timeText: formatTime(timeLeft)
    // The draw in W, null when unknown.
    readonly property var rate: info?.rate_w ?? null
    readonly property string profile: info?.profile ?? ""
    readonly property var profiles: info?.profiles ?? []
    readonly property var degraded: info?.degraded ?? null
    readonly property int low: info?.low ?? 15
    readonly property int critical: info?.critical ?? 5
    readonly property string level: levelOf(info)
    readonly property string glyph: glyphOf(info)
    // Battery mode (166): on the battery, motion calms down (long
    // animations shortened, pulsing dots held still).
    readonly property bool batteryMode: info?.battery_mode ?? false

    function charging(p: var): bool {
        return (p?.charge ?? "") === "charging";
    }

    // "critical" | "low" | "normal"; low and critical only on the battery.
    function levelOf(p: var): string {
        if (!(p?.on_battery ?? false))
            return "normal";
        const pc = p.percent ?? 0;
        if (pc <= (p.critical ?? 5))
            return "critical";
        if (pc <= (p.low ?? 15))
            return "low";
        return "normal";
    }

    // The Material Symbols glyph: the fill level in seven steps, the
    // charging ones while charging, `power` on AC when not charging.
    function glyphOf(p: var): string {
        const pc = p?.percent ?? 0;
        if (charging(p))
            return pc >= 95 ? "battery_charging_full" : pc >= 80 ? "battery_charging_80" : pc >= 60 ? "battery_charging_60" : pc >= 50 ? "battery_charging_50" : pc >= 30 ? "battery_charging_30" : "battery_charging_20";
        if (!(p?.on_battery ?? false))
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

    function setProfile(name: string): void {
        if (name === "" || name === root.profile)
            return;
        Daemon.send({
            type: "power_profile",
            profile: name
        });
    }
}

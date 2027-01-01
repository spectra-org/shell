pragma ComponentBehavior: Bound

import QtQuick
import "../../../modules/phone/connect.js" as P

// What the lock's battery entry shows, for both looks (176): the laptop,
// then every listed connect device with a battery (in the `[connect]
// devices` order, at most `max_rows`; away ones with their last charge),
// and at "full" also the wireless peripherals (mouse, keyboard, headset,
// controller) that report a charge. Without UPower (a desktop) only the
// devices.
//   privacy: "full" | "glance"
//   devices: [{kind, name, level (0..1), charging, time, glyph, mark}]
//            (fromPower() maps power@1's batteries; time: seconds to empty or to full,
//            0 unknown; glyph and mark: power@1's, the laptop only)
//   low, critical: power@1's thresholds
//   connect: ConnectInfo
//   (read) laptop, laptopInfo (a power state for BatteryTone), others
//          [{glyph, chargeGlyph, name, level, charging, away, seen}], shown
QtObject {
    id: root

    property string privacy: "full"
    property var devices: []
    property var connect: null
    property int low: 15
    property int critical: 5

    readonly property var laptop: (devices ?? []).find(d => d.kind === "laptop") ?? null
    readonly property var others: (connect?.enable !== true ? [] : P.lockDevices(connect).map(d => ({
                    glyph: P.glyph(Object.assign({}, d, {
                        battery: null
                    })),
                    chargeGlyph: P.glyph(d),
                    name: d.name,
                    level: (d.reachable ? P.charge(d) : d.last_charge) / 100,
                    charging: P.charging(d),
                    away: !d.reachable,
                    seen: d.reachable ? 0 : (d.last_seen_ms ?? 0)
                }))).concat(privacy !== "full" ? [] : (devices ?? []).filter(d => d.kind !== "laptop").map(d => ({
                glyph: root.glyph(d),
                chargeGlyph: root.glyph(d),
                name: d.name || d.kind,
                level: d.level,
                charging: d.charging,
                away: false,
                seen: 0
            })))
    readonly property var shown: (laptop ? [laptop] : []).concat(others)

    readonly property var laptopInfo: laptop === null ? null : {
        percent: Math.round(laptop.level * 100),
        charge: laptop.charging ? "charging" : "discharging",
        onBattery: !laptop.charging,
        glyph: laptop.glyph ?? "",
        level: laptop.mark,
        low: root.low,
        critical: root.critical
    }

    // power@1's batteries as this entry draws them; the laptop's glyph and
    // mark (low, critical) are power@1's own.
    function fromPower(state) {
        return (state?.batteries ?? []).map(b => {
            const laptop = b.device === "laptop";
            return {
                kind: b.device,
                name: b.name,
                level: b.percent / 100,
                charging: b.charge === "charging",
                time: laptop ? b.timeLeftS : 0,
                glyph: laptop ? state.glyph : undefined,
                mark: laptop ? state.level : undefined
            };
        });
    }

    // "3 h 12 min left", "1 h 05 min to full"; "" unknown.
    function timeText(d) {
        const t = BatteryRules.formatTime(Math.round(d?.time ?? 0));
        return t === "" ? "" : t + (d.charging ? " to full" : " left");
    }

    function glyph(d) {
        switch (d.kind) {
        case "mouse":
            return "mouse";
        case "keyboard":
            return "keyboard";
        case "headset":
            return "headphones";
        case "gamepad":
            return "sports_esports";
        default:
            return d.charging ? "battery_charging_full" : "battery_full";
        }
    }
}

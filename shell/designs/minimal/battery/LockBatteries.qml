pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import "../../../modules/power"
import "../../../modules/connect/connect.js" as P

// What the lock's battery entry shows, for both looks (176): the laptop,
// then every listed connect device with a battery (in the `[connect]
// devices` order, at most `max_rows`; away ones with their last charge),
// and at "full" also the wireless peripherals (mouse, keyboard, headset,
// controller) that report a charge. Without UPower (a desktop) only the
// devices; UPower is then never touched.
//   privacy: "full" | "glance"
//   devices: [{kind, name, level (0..1), charging, time}] (fromUPower()
//            reads them; time: seconds to empty or to full, 0 unknown, the
//            laptop only)
//   connect: ConnectInfo
//   (read) laptop, laptopInfo (a power state for BatteryTone), others
//          [{glyph, chargeGlyph, name, level, charging, away, seen}], shown
QtObject {
    id: root

    property string privacy: "full"
    property var devices: []
    property var connect: null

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
        on_battery: !laptop.charging,
        low: Power.info?.low ?? 15,
        critical: Power.info?.critical ?? 5
    }

    function kindOf(d) {
        if (d.isLaptopBattery)
            return "laptop";
        switch (d.type) {
        case UPowerDeviceType.Mouse:
            return "mouse";
        case UPowerDeviceType.Keyboard:
            return "keyboard";
        case UPowerDeviceType.Headset:
        case UPowerDeviceType.Headphones:
            return "headset";
        case UPowerDeviceType.GamingInput:
            return "gamepad";
        default:
            return "";
        }
    }

    function fromUPower() {
        const out = [];
        for (const d of UPower.devices.values) {
            const kind = kindOf(d);
            if (kind === "" || !d.ready)
                continue;
            out.push({
                kind: kind,
                name: d.model || "",
                level: d.percentage,
                charging: d.state === UPowerDeviceState.Charging,
                time: kind !== "laptop" ? 0 : d.state === UPowerDeviceState.Charging ? d.timeToFull : d.state === UPowerDeviceState.Discharging ? d.timeToEmpty : 0
            });
        }
        return out;
    }

    // "3 h 12 min left", "1 h 05 min to full"; "" unknown.
    function timeText(d) {
        const t = Power.formatTime(Math.round(d?.time ?? 0));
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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "../../core"
import "../../modules/lock"
import "../../modules/power"
import "../../modules/connect"
import "../../modules/connect/connect.js" as P
import "blocks"

// Batteries on the lock: the laptop battery and every listed device in
// reach with a charge (175, PL2: its name and charge, also at "glance";
// in the `[connect] devices` order, at most `max_rows`), and with "full" also
// wireless peripherals (mouse, keyboard, headset, controller) that report
// a charge. LockView hides it when there is none. Without UPower (a
// desktop) only the devices; UPower is then never touched.
//   privacy: "full" | "glance"
//   devices: [{kind, name, level (0..1), charging, time}] (default: from
//            UPower; time: seconds to empty or to full, 0 unknown, the
//            laptop only)
//   connect: ConnectInfo (default: live)
LockCard {
    id: card

    property string privacy: "full"
    property var devices: Lock.upower ? fromUPower() : []
    property var connect: Connect.info
    readonly property var connectRows: connect?.enable !== true ? [] : P.lockRows(connect).map(d => ({
                kind: "connect",
                glyph: P.glyph(d),
                name: d.name,
                level: P.charge(d) / 100,
                charging: P.charging(d)
            }))
    readonly property var shown: (devices ?? []).filter(d => privacy === "full" || d.kind === "laptop").concat(connectRows)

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
        const t = Power.formatTime(Math.round(d.time ?? 0));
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
        case "connect":
            return d.glyph;
        default:
            return d.charging ? "battery_charging_full" : "battery_full";
        }
    }

    icon: "battery_full"
    label: "Battery"

    Repeater {
        model: card.shown

        RowLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            spacing: Look.space.sm

            Icon {
                name: card.glyph(row.modelData)
                size: Look.icon.md
                color: row.modelData.level < 0.15 ? Theme.error : Theme.onSurface
            }
            Label {
                Layout.fillWidth: true
                role: "body"
                elide: Text.ElideRight
                text: row.modelData.kind === "laptop" ? "This device" : (row.modelData.name || row.modelData.kind)
            }
            Label {
                visible: text !== ""
                role: "bodySmall"
                tabular: true
                color: Theme.onSurfaceVariant
                text: card.timeText(row.modelData)
            }
            Label {
                role: "bodyStrong"
                tabular: true
                color: row.modelData.level < 0.15 ? Theme.error : Theme.onSurface
                text: Math.round(row.modelData.level * 100) + " %"
            }
        }
    }
}

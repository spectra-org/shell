pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "../../core"
import "../../modules/lock"
import "../../modules/power"
import "../../modules/connect"
import "../../modules/connect/connect.js" as P
import "battery"
import "blocks"

// The lock's "battery" entry, LD1: one Power card. The laptop as the
// hero (its percent, time left, the stepped battery glyph, a level bar),
// then every listed connect device with a battery as a ring (in the
// `[connect] devices` order, at most `max_rows`; away ones dashed with
// "away"), and with "full" also the wireless peripherals (mouse, keyboard,
// headset, controller) that report a charge. The same at "glance" but
// without the peripherals. LockView hides it when there is none. Without
// UPower (a desktop) only the devices; UPower is then never touched.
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
    readonly property var laptop: (devices ?? []).find(d => d.kind === "laptop") ?? null
    readonly property var rings: (connect?.enable !== true ? [] : P.lockDevices(connect).map(d => ({
                    glyph: P.glyph(Object.assign({}, d, {
                        battery: null
                    })),
                    name: d.name,
                    level: (d.reachable ? P.charge(d) : d.last_charge) / 100,
                    charging: P.charging(d),
                    away: !d.reachable
                }))).concat(privacy !== "full" ? [] : (devices ?? []).filter(d => d.kind !== "laptop").map(d => ({
                glyph: card.glyph(d),
                name: d.name || d.kind,
                level: d.level,
                charging: d.charging,
                away: false
            })))
    readonly property var shown: (laptop ? [laptop] : []).concat(rings)

    // The laptop as a power state for BatteryTone and Power.glyphOf.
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

    icon: "bolt"
    label: "Power"

    BatteryTone {
        id: tone
        info: card.laptopInfo
    }

    // The laptop: the percent in display type, its name and time left, the glyph.
    RowLayout {
        visible: card.laptop !== null
        Layout.fillWidth: true
        spacing: Look.space.sm + Look.space.xs / 2

        Row {
            Layout.alignment: Qt.AlignBottom
            Label {
                id: hero
                role: "display"
                tabular: true
                color: tone.number
                text: card.laptopInfo?.percent ?? ""
            }
            Label {
                anchors.baseline: hero.baseline
                leftPadding: Look.space.xs / 2
                role: "headline"
                color: tone.number
                text: "%"
            }
        }
        Column {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: Look.space.xs / 2
            spacing: Look.space.xs / 2

            Label {
                role: "bodyStrong"
                text: "This laptop"
            }
            Label {
                visible: text !== ""
                width: parent.width
                elide: Text.ElideRight
                role: "bodySmall"
                tabular: true
                color: tone.level !== "normal" ? tone.warn : Theme.onSurfaceVariant
                text: card.laptop ? card.timeText(card.laptop) : ""
            }
        }
        Icon {
            Layout.alignment: Qt.AlignBottom
            name: Power.glyphOf(card.laptopInfo)
            size: Look.icon.lg
            filled: true
            color: tone.icon
        }
    }
    // Its level.
    Rectangle {
        visible: card.laptop !== null
        Layout.fillWidth: true
        implicitHeight: Look.space.xs + Look.space.xs / 2
        radius: Look.radiusFull
        color: Theme.surfaceContainerHighest

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, card.laptop?.level ?? 0))
            height: parent.height
            radius: Look.radiusFull
            color: tone.icon
        }
    }

    // The devices and peripherals, four to a row.
    Flow {
        id: ringFlow
        visible: card.rings.length > 0
        Layout.fillWidth: true
        Layout.topMargin: card.laptop !== null ? Look.space.xs + Look.space.xs / 2 : 0
        spacing: Look.space.sm

        Repeater {
            model: card.rings

            BatteryRing {
                required property var modelData
                width: (ringFlow.width - 3 * ringFlow.spacing) / 4
                glyph: modelData.glyph
                name: modelData.name
                level: modelData.level
                charging: modelData.charging
                away: modelData.away
            }
        }
    }
}

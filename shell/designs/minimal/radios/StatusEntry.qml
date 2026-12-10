import QtQuick
import ".."
import "../../../modules/bluetooth"
import "../../../modules/network"
import "../../../modules/power"
import "../../../modules/radios"
import "../battery"
import "../blocks"
import "glyphs.js" as G

// The bar's `status` entry (166 NW3): Wi-Fi, Bluetooth and the battery in
// one pill, each its own popout. A glyph without its hardware (no Wi-Fi
// card, no adapter, no battery) takes no space; Bluetooth also goes while
// off. Empty (no layout space) when none shows: a desktop is unchanged.
// The `wifi` and `bluetooth` entries are one slot of it on their own.
//   icons:    which glyphs, in order ("wifi", "bluetooth", "battery")
//   pill:     draw the pill (false: the lone `wifi` / `bluetooth` entries)
//   grouped:  in the bar's status group, whose pill pads it (no own padding)
//   popouts:  the bar's BarPopoutState (null: none, e.g. the gallery)
//   net, bt, airplane, power: shown instead of the live ones (gallery)
Item {
    id: root

    property var icons: ["wifi", "bluetooth", "battery"]
    property bool pill: true
    property bool grouped: false
    property var popouts: null
    property var net: Wifi.view
    property var bt: Bt.view
    property bool airplane: Radios.airplane
    property var power: Power.info

    readonly property var wifiLook: net.present ? G.wifi(net, airplane) : null
    readonly property var btLook: airplane ? null : G.bluetooth(bt)
    readonly property bool hasBattery: power?.present ?? false
    readonly property var shown: icons.filter(i => i === "wifi" ? wifiLook !== null : i === "bluetooth" ? btLook !== null : i === "battery" ? hasBattery : false)
    readonly property bool empty: shown.length === 0

    implicitWidth: Look.barPillWidth
    implicitHeight: body.implicitHeight

    Pill {
        id: body
        visible: !root.empty
        anchors.horizontalCenter: parent.horizontalCenter
        padding: root.grouped ? 0 : Look.barWsGap
        spacing: Look.barWsGap
        color: root.pill ? Look.surfaceColor("high") : "transparent"

        Repeater {
            model: root.shown

            Loader {
                required property string modelData
                sourceComponent: modelData === "wifi" ? wifiSlot : modelData === "bluetooth" ? btSlot : batterySlot
            }
        }
    }

    Component {
        id: wifiSlot
        RadioSlot {
            kind: "wifi"
            popouts: root.popouts
            glyph: root.wifiLook?.glyph ?? ""
            tone: root.wifiLook?.tone ?? "quiet"
            pulse: root.wifiLook?.pulse ?? false
            label: root.airplane ? "Airplane mode" : root.net.current ? "Wi-Fi, " + root.net.current.name + " " + Math.round(root.net.current.signal * 100) + " %" : "Wi-Fi, not connected"
        }
    }
    Component {
        id: btSlot
        RadioSlot {
            kind: "bluetooth"
            popouts: root.popouts
            glyph: root.btLook?.glyph ?? ""
            tone: root.btLook?.tone ?? "idle"
            label: {
                const on = root.bt.paired.filter(d => d.connected);
                return on.length > 0 ? "Bluetooth, " + on.map(d => d.name + (d.battery >= 0 ? " " + d.battery + " %" : "")).join(", ") : "Bluetooth";
            }
        }
    }
    Component {
        id: batterySlot
        BatteryEntry {
            width: Look.barWsSlot
            height: Look.barWsSlot
            popouts: root.popouts
            info: root.power
        }
    }
}
